#!/usr/bin/env python3
"""Report ASC review status for pilot + Wave 1 via API. Read-only.
Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8_BASE64.
Optional: PILOT_SUBMISSION_ID.
"""
import base64, csv, os, time
import jwt, requests

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
P8 = base64.b64decode(os.environ["ASC_KEY_P8_BASE64"]).decode()
BASE = "https://api.appstoreconnect.apple.com"
PILOT_SUBMISSION_ID = os.environ.get(
    "PILOT_SUBMISSION_ID", "ac7f7bf1-3b7c-4d93-a292-afd9c8b6875a")
SLUGS = ("neonbrickbreaker crystalguardtd jewelquestmatch3 turbolaneracer "
         "sudokuzengarden minigolfgreens dungeoncrawlermini pianotilesrhythm "
         "chessendgametrainer tinykingdombuilder").split()

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 1100,
                       "aud": "appstoreconnect-v1"}, P8, algorithm="ES256",
                      headers={"kid": KEY_ID, "typ": "JWT"})

S = requests.Session()
def req(path):
    r = S.get(BASE + path, headers={"Authorization": f"Bearer {token()}"},
              timeout=120)
    print(f"GET {path.split('?')[0]} -> {r.status_code}", flush=True)
    if r.status_code != 200:
        print("  ERROR BODY:", r.text[:2000], flush=True)
        return {}
    return r.json() if r.text else {}

def main():
    rows = {r["slug"]: r for r in csv.DictReader(open("appstore-metadata.csv"))}
    for slug in SLUGS:
        bundle = rows[slug]["bundle_id"]
        d = req(f"/v1/apps?filter[bundleId]={bundle}")
        if not d.get("data"):
            print(f"STATUS {slug} bundle={bundle} app=NOT_FOUND")
            continue
        app = d["data"][0]; app_id = app["id"]
        name = app["attributes"].get("name")
        d = req(f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")
        vers = d.get("data", [])
        if not vers:
            print(f"STATUS {slug} app_id={app_id} name={name!r} version=NONE")
            continue
        for v in vers:
            a = v["attributes"]
            print(f"STATUS {slug} app_id={app_id} name={name!r} "
                  f"version={a.get('versionString')} version_id={v['id']} "
                  f"appStoreState={a.get('appStoreState')} "
                  f"appVersionState={a.get('appVersionState')} "
                  f"releaseType={a.get('releaseType')} "
                  f"created={a.get('createdDate')}")
    d = req(f"/v1/reviewSubmissions/{PILOT_SUBMISSION_ID}")
    if d.get("data"):
        a = d["data"]["attributes"]
        print(f"PILOT_SUBMISSION id={PILOT_SUBMISSION_ID} state={a.get('state')} "
              f"submittedDate={a.get('submittedDate')} platform={a.get('platform')}")
    else:
        print(f"PILOT_SUBMISSION id={PILOT_SUBMISSION_ID} state=NOT_FOUND")
    d = req(f"/v1/reviewSubmissions/{PILOT_SUBMISSION_ID}/items")
    for item in d.get("data", []):
        a = item.get("attributes", {})
        print(f"PILOT_SUBMISSION_ITEM id={item['id']} state={a.get('state')}")

if __name__ == "__main__":
    main()
