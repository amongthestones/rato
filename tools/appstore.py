"""Fills in Rato's App Store page: python3 tools/appstore.py [info|images|build N]
Texts come from design/appstore/listing.md, images from design/appstore/out.
Never submits for review. Uses the App Store Connect helper in ~/Projects/verba."""
import hashlib, os, sys, urllib.request

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.expanduser("~/Projects/verba/tools"))
from asc import call, rel

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = "6849890843"
SITE = "https://amongthestones.com"
LOCALES = {"en-US": ("English", "en", "/rato/", "#privacy"), "es-ES": ("Spanish (Spain)", "es", "/es/rato/", "#privacidad")}
SLOTS = {"iphone": "APP_IPHONE_67", "ipad": "APP_IPAD_PRO_3GEN_129"}
NOTES = """You need an iPhone and an iPad, both with Bluetooth on. No account or sign-in is needed.

1. Open Rato on the iPhone and allow Bluetooth.
2. Tap Choose your iPad, pick the iPad and accept the pairing request.
3. If the iPad isn't listed, open Rato on the iPad too and tap Pair with iPhone.
4. Slide a finger on the iPhone to move the pointer on the iPad.

Rato acts as a standard Bluetooth trackpad (HID over GATT), published with CBPeripheralManager. The bluetooth-peripheral background mode keeps the iPad paired when the iPhone app is briefly in the background. The iPad hides its on-screen keyboard while a Bluetooth keyboard or trackpad is connected; the keyboard button in Rato brings it back."""


def listing(heading):
    text = open(f"{ROOT}/design/appstore/listing.md").read().split(f"\n## {heading}\n")[1].split("\n## ")[0]
    parts = (p.split("\n", 1) for p in text.split("\n### ")[1:])
    return {name.strip().lower(): body.strip() for name, body in parts}


def patch(kind, ident, attributes=None, relationships=None):
    data = {"type": kind, "id": ident}
    if attributes:
        data["attributes"] = attributes
    if relationships:
        data["relationships"] = relationships
    return call("PATCH", f"/v1/{kind}/{ident}", {"data": data})


def post(kind, attributes, relationships):
    return call("POST", f"/v1/{kind}", {"data": {"type": kind, "attributes": attributes, "relationships": relationships}})["data"]


def localize(kind, parent_kind, parent, name, locale, attributes):
    found = call("GET", f"/v1/{parent_kind}/{parent}/{kind}")["data"]
    old = next((x for x in found if x["attributes"]["locale"] == locale), None)
    if old:
        patch(kind, old["id"], attributes)
    else:
        post(kind, {"locale": locale, **attributes}, {name: rel(parent_kind, parent)})


def info(version, app_info):
    patch("apps", APP, {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"})
    patch("appInfos", app_info, relationships={"primaryCategory": rel("appCategories", "UTILITIES"),
                                              "secondaryCategory": rel("appCategories", "PRODUCTIVITY")})
    patch("appStoreVersions", version, {"copyright": "2026 Jimmy Baum", "usesIdfa": False})
    for locale, (heading, _, page, privacy) in LOCALES.items():
        t = listing(heading)
        localize("appInfoLocalizations", "appInfos", app_info, "appInfo", locale,
                 {"name": t["name"], "subtitle": t["subtitle"], "privacyPolicyUrl": SITE + page + privacy})
        localize("appStoreVersionLocalizations", "appStoreVersions", version, "appStoreVersion", locale,
                 {"description": t["description"], "keywords": t["keywords"], "supportUrl": SITE + page})
        print("texts", locale)
    # Contact details come from the TestFlight page, so they stay out of this repo
    beta = call("GET", f"/v1/apps/{APP}/betaAppReviewDetail")["data"]["attributes"]
    contact = {k: beta[k] for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")}
    detail = call("GET", f"/v1/appStoreVersions/{version}/appStoreReviewDetail")["data"]
    attributes = {**contact, "demoAccountRequired": False, "notes": NOTES}
    if detail:
        patch("appStoreReviewDetails", detail["id"], attributes)
    else:
        post("appStoreReviewDetails", attributes, {"appStoreVersion": rel("appStoreVersions", version)})
    print("review notes")


def images(version):
    for loc in call("GET", f"/v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"]:
        lang = LOCALES[loc["attributes"]["locale"]][1]
        sets = call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
        for device, slot in SLOTS.items():
            box = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == slot), None) or post(
                "appScreenshotSets", {"screenshotDisplayType": slot},
                {"appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc["id"])})
            for old in call("GET", f"/v1/appScreenshotSets/{box['id']}/appScreenshots")["data"]:
                call("DELETE", f"/v1/appScreenshots/{old['id']}")
            folder = f"{ROOT}/design/appstore/out/{device}/{lang}"
            for name in sorted(n for n in os.listdir(folder) if n.endswith(".png")):
                data = open(f"{folder}/{name}", "rb").read()
                shot = post("appScreenshots", {"fileName": name, "fileSize": len(data)},
                            {"appScreenshotSet": rel("appScreenshotSets", box["id"])})
                for op in shot["attributes"]["uploadOperations"]:
                    headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
                    urllib.request.urlopen(urllib.request.Request(
                        op["url"], data=data[op["offset"]:op["offset"] + op["length"]], method=op["method"], headers=headers))
                patch("appScreenshots", shot["id"], {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()})
                print("image", lang, device, name)


def attach(version, number):
    found = call("GET", f"/v1/builds?filter[app]={APP}&filter[version]={number}")["data"]
    state = found[0]["attributes"]["processingState"] if found else "missing"
    if state != "VALID":
        sys.exit(f"Build {number}: {state}")
    call("PATCH", f"/v1/appStoreVersions/{version}/relationships/build", rel("builds", found[0]["id"]))
    print("build", number, "attached")


if __name__ == "__main__":
    version = next(v["id"] for v in call("GET", f"/v1/apps/{APP}/appStoreVersions")["data"]
                   if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "REJECTED", "DEVELOPER_REJECTED", "METADATA_REJECTED"))
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "info":
        info(version, next(i["id"] for i in call("GET", f"/v1/apps/{APP}/appInfos")["data"]
                           if i["attributes"]["state"] != "READY_FOR_DISTRIBUTION"))
    elif command == "images":
        images(version)
    elif command == "build" and len(sys.argv) > 2:
        attach(version, sys.argv[2])
    else:
        sys.exit(__doc__)
