#!/usr/bin/env python3
"""
Camera discovery script.

Given one or more ONVIF device service URLs, fetches the XML capabilities
document and extracts basic information about the camera. Outputs a JSON
array of camera objects to stdout.

This is intentionally simple and robust rather than feature-complete.
"""

import argparse
import json
import sys
import xml.etree.ElementTree as ET
from typing import Any, Dict, List

import requests


def fetch_onvif_xml(url: str, timeout: float) -> str:
    try:
        resp = requests.get(url, timeout=timeout)
        resp.raise_for_status()
        return resp.text
    except requests.exceptions.Timeout:
        raise RuntimeError(f"Timeout while fetching ONVIF XML from {url}")
    except requests.RequestException as exc:
        raise RuntimeError(f"Error fetching ONVIF XML from {url}: {exc}") from exc


def parse_camera_info(url: str, xml_text: str) -> Dict[str, Any]:
    """
    Parse a minimal subset of ONVIF Device/Media capabilities XML.
    We try to extract:
      - device name (if present)
      - manufacturer / model (if present)
      - RTSP or HTTP streaming endpoint
    """
    root = ET.fromstring(xml_text)

    ns = {
        "tds": "http://www.onvif.org/ver10/device/wsdl",
        "tt": "http://www.onvif.org/ver10/schema",
    }

    # Name (DeviceInformation / FriendlyName)
    name = None
    manu = None
    model = None
    rtsp_url = None

    # These lookups are best-effort and will silently return None if missing.
    dev_info = root.find(".//tt:DeviceInformation", ns)
    if dev_info is not None:
        manu_elem = dev_info.find("tt:Manufacturer", ns)
        model_elem = dev_info.find("tt:Model", ns)
        if manu_elem is not None and manu_elem.text:
            manu = manu_elem.text.strip()
        if model_elem is not None and model_elem.text:
            model = model_elem.text.strip()

    friendly_name_elem = root.find(".//tt:Name", ns)
    if friendly_name_elem is not None and friendly_name_elem.text:
        name = friendly_name_elem.text.strip()

    # RTSP or streaming URL – often appears as XAddr or URI
    xaddr_elem = root.find(".//tt:XAddr", ns)
    if xaddr_elem is not None and xaddr_elem.text:
        rtsp_url = xaddr_elem.text.strip()

    # Fallbacks if some fields are missing
    if not name:
        name = url

    return {
        "onvif_url": url,
        "name": name,
        "manufacturer": manu,
        "model": model,
        "stream_url": rtsp_url,
    }


def discover_cameras(urls: List[str], timeout: float) -> List[Dict[str, Any]]:
    cameras: List[Dict[str, Any]] = []
    for url in urls:
        try:
            xml_text = fetch_onvif_xml(url, timeout)
            camera_info = parse_camera_info(url, xml_text)
            cameras.append(camera_info)
        except Exception as exc:  # noqa: BLE001
            # We do not abort on a single camera failure – log to stderr and continue.
            print(f"[camera_discovery] Skipping {url}: {exc}", file=sys.stderr)
    return cameras


def parse_args(argv: List[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Discover ONVIF cameras and output JSON metadata."
    )
    parser.add_argument(
        "--url",
        dest="urls",
        action="append",
        required=True,
        help="ONVIF device service URL (can be specified multiple times)",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=3.0,
        help="HTTP timeout in seconds for each camera (default: 3.0)",
    )
    return parser.parse_args(argv)


def main(argv: List[str]) -> int:
    args = parse_args(argv)
    cameras = discover_cameras(args.urls, args.timeout)
    json.dump(cameras, sys.stdout, indent=2, sort_keys=True)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))