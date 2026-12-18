#!/usr/bin/env python3
"""Submit one app version for App Store review via ASC API. Idempotent-ish.
Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8_BASE64, SLUG.
Data: appstore-metadata.csv row for slug; screenshots-pilot/**/slug/{menu,play}.png
"""
import base64, csv, glob, hashlib, json, os, sys, time
import jwt, requests

SLUG = os.environ.get("SLUG", "neonbrickbreaker")
SUBMIT = os.environ.get("SUBMIT", "true").lower() not in ("false","0","no")
KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
P8 = base64.b64decode(os.environ["ASC_KEY_P8_BASE64"]).decode()
BASE = "https://api.appstoreconnect.apple.com"
COPYRIGHT = "2026 MR SAQLAIN PRODUCTIONS (SMC-PRIVATE) LIMITED"
REVIEW_NOTES = ("Paid offline game. No account, login, ads, in-app purchases, or data "
                "collection. All content is available immediately after launch; tap Play "
                "to start. Privacy policy is also in-app under Settings.")

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 1100,
                       "aud": "appstoreconnect-v1"}, P8, algorithm="ES256",
                      headers={"kid": KEY_ID, "typ": "JWT"})

S = requests.Session()
def req(method, path, body=None, ok=(200, 201, 204), fatal=True):
    url = path if path.startswith("http") else BASE + path
    r = S.request(method, url, json=body,
                  headers={"Authorization": f"Bearer {token()}",
                           "Content-Type": "application/json"}, timeout=120)
    print(f"{method} {path.split('?')[0]} -> {r.status_code}", flush=True)
    if r.status_code not in ok:
        print("  ERROR BODY:", r.text[:2000], flush=True)
        if fatal:
            raise SystemExit(f"FAILED {method} {path} {r.status_code}")
        return r.status_code, {}
    return r.status_code, (r.json() if r.text else {})

def main():
    rows = list(csv.DictReader(open("appstore-metadata.csv")))
    m = next(r for r in rows if r["slug"] == SLUG)
    desc = m["description"].replace("\\n", "\n")
    print("slug", SLUG, "bundle", m["bundle_id"], "price", m["price_usd"])

    _, d = req("GET", f"/v1/apps?filter[bundleId]={m['bundle_id']}")
    app = d["data"][0]; app_id = app["id"]
    print("app_id", app_id, app["attributes"].get("name"))
    req("PATCH", f"/v1/apps/{app_id}", {"data": {"type": "apps", "id": app_id,
        "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}},
        fatal=False)

    _, d = req("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")
    vers = [v for v in d["data"] if v["attributes"]["versionString"] == "1.0"]
    ver = vers[0] if vers else d["data"][0]
    ver_id = ver["id"]
    print("version", ver_id, ver["attributes"]["versionString"], ver["attributes"]["appStoreState"])
    if ver["attributes"]["appStoreState"] in ("WAITING_FOR_REVIEW", "IN_REVIEW",
                                              "PENDING_DEVELOPER_RELEASE", "READY_FOR_SALE"):
        print("ALREADY SUBMITTED state", ver["attributes"]["appStoreState"]); return
    req("PATCH", f"/v1/appStoreVersions/{ver_id}", {"data": {"type": "appStoreVersions",
        "id": ver_id, "attributes": {"copyright": COPYRIGHT, "releaseType": "AFTER_APPROVAL"}}})

    # --- appInfo: categories, localizations, age rating ---
    _, d = req("GET", f"/v1/apps/{app_id}/appInfos")
    info = next((i for i in d["data"] if i["attributes"].get("appStoreState") in
                 ("PREPARE_FOR_SUBMISSION", "WAITING_FOR_REVIEW")), d["data"][0])
    info_id = info["id"]; print("appInfo", info_id, info["attributes"])

    _, cats = req("GET", "/v1/appCategories?filter[platforms]=IOS&limit=200", fatal=False)
    cat_ids = [c["id"] for c in cats.get("data", [])]
    print("categories sample", [c for c in cat_ids if "GAME" in c or "ARCADE" in c])
    sub = m["primary_category"].split(">")[-1].strip().upper()  # ARCADE
    sub_id = next((c for c in cat_ids if c.endswith(sub)), None) or ("GAMES_CASUAL" if "GAMES_CASUAL" in cat_ids else None)
    rel = {"primaryCategory": {"data": {"type": "appCategories", "id": "GAMES"}}}
    if sub_id:
        rel["primarySubcategoryOne"] = {"data": {"type": "appCategories", "id": sub_id}}
    req("PATCH", f"/v1/appInfos/{info_id}", {"data": {"type": "appInfos", "id": info_id,
        "relationships": rel}}, fatal=False)

    _, d = req("GET", f"/v1/appInfos/{info_id}/appInfoLocalizations")
    for loc in d["data"]:
        if loc["attributes"]["locale"].startswith("en"):
            req("PATCH", f"/v1/appInfoLocalizations/{loc['id']}",
                {"data": {"type": "appInfoLocalizations", "id": loc["id"], "attributes": {
                    "subtitle": m["subtitle"], "privacyPolicyUrl": m["privacy_policy_url"]}}},
                fatal=False)

    _, d = req("GET", f"/v1/appInfos/{info_id}/ageRatingDeclaration", fatal=False)
    if d.get("data"):
        ard = d["data"]["id"]
        cur = d["data"].get("attributes", {})
        print("ageRating current", json.dumps(cur))
        bool_fields = {"gambling", "lootBox", "unrestrictedWebAccess", "socialMedia",
            "socialMediaAgeRestricted", "userGeneratedContent", "messagingAndChat",
            "healthOrWellnessTopics", "parentalControls", "advertising",
            "datingAndRelationships", "sharedLocation", "ageAssurance"}
        skip = {"ageRatingOverride", "kidsAgeBand", "ageRatingOverrideV2",
                "developerAgeRatingInfoUrl", "gracRatingClassificationNumber",
                "koreaAgeRatingOverride"}
        attrs = {}
        for k, v in cur.items():
            if k in skip: continue
            attrs[k] = False if (k in bool_fields or isinstance(v, bool)) else "NONE"
        for k in bool_fields:
            attrs.setdefault(k, False)
        print("ageRating patch", json.dumps(attrs))
        req("PATCH", f"/v1/ageRatingDeclarations/{ard}",
            {"data": {"type": "ageRatingDeclarations", "id": ard, "attributes": attrs}},
            fatal=False)

    # --- version localization ---
    _, d = req("GET", f"/v1/appStoreVersions/{ver_id}/appStoreVersionLocalizations")
    vloc = next((l for l in d["data"] if l["attributes"]["locale"].startswith("en")), d["data"][0])
    vloc_id = vloc["id"]
    req("PATCH", f"/v1/appStoreVersionLocalizations/{vloc_id}",
        {"data": {"type": "appStoreVersionLocalizations", "id": vloc_id, "attributes": {
            "description": desc, "keywords": m["keywords"],
            "promotionalText": m["promotional_text"], "supportUrl": m["support_url"],
            "marketingUrl": None}}})
    # verify consistency read-back (UI had wrong support/marketing/copyright)
    _, d = req("GET", f"/v1/appStoreVersionLocalizations/{vloc_id}")
    la = d["data"]["attributes"]
    print("verify localization supportUrl", la.get("supportUrl"),
          "marketingUrl", la.get("marketingUrl"))
    if la.get("supportUrl") != m["support_url"] or la.get("marketingUrl"):
        raise SystemExit("Localization URL mismatch after PATCH")
    _, d = req("GET", f"/v1/appStoreVersions/{ver_id}")
    print("verify copyright", d["data"]["attributes"].get("copyright"))
    if d["data"]["attributes"].get("copyright") != COPYRIGHT:
        raise SystemExit("Copyright mismatch after PATCH")

    # --- screenshots ---
    shots = []
    for name in ("menu.png", "play.png"):
        hits = glob.glob(f"screenshots/{SLUG}/{name}") or glob.glob(f"screenshots-pilot/**/{SLUG}/{name}", recursive=True)
        if hits: shots.append(hits[0])
    print("screenshots", shots)
    if len(shots) < 2: raise SystemExit("Missing menu/play screenshots for "+SLUG)
    _, d = req("GET", f"/v1/appStoreVersionLocalizations/{vloc_id}/appScreenshotSets")
    existing = {s["attributes"]["screenshotDisplayType"]: s["id"] for s in d["data"]}
    print("existing screenshot sets", existing)
    set_id = None
    for dtype in ("APP_IPHONE_69", "APP_IPHONE_67"):
        if dtype in existing:
            set_id = existing[dtype]; print("using existing set", dtype); break
    if not set_id:
        for dtype in ("APP_IPHONE_69", "APP_IPHONE_67"):
            st, d = req("POST", "/v1/appScreenshotSets", {"data": {
                "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": dtype},
                "relationships": {"appStoreVersionLocalization": {
                    "data": {"type": "appStoreVersionLocalizations", "id": vloc_id}}}}},
                fatal=False)
            if st in (200, 201):
                set_id = d["data"]["id"]; print("created set", dtype, set_id); break
    if set_id:
        _, d = req("GET", f"/v1/appScreenshotSets/{set_id}/appScreenshots")
        have = {s["attributes"].get("fileName") for s in d["data"]
                if s["attributes"].get("assetDeliveryState", {}).get("state") == "COMPLETE"}
        print("screenshots already complete", have)
        for path in shots:
            fname = f"{SLUG}-{os.path.basename(path)}"
            if fname in have: continue
            data = open(path, "rb").read()
            st, d = req("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots",
                "attributes": {"fileName": fname, "fileSize": len(data)},
                "relationships": {"appScreenshotSet": {
                    "data": {"type": "appScreenshotSets", "id": set_id}}}}}, fatal=False)
            if st not in (200, 201): continue
            shot_id = d["data"]["id"]
            for op in d["data"]["attributes"]["uploadOperations"]:
                chunk = data[op["offset"]:op["offset"] + op["length"]]
                hdrs = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
                r = requests.request(op["method"], op["url"], data=chunk, headers=hdrs, timeout=300)
                print("  upload chunk", r.status_code)
            req("PATCH", f"/v1/appScreenshots/{shot_id}", {"data": {"type": "appScreenshots",
                "id": shot_id, "attributes": {"uploaded": True,
                "sourceFileChecksum": hashlib.md5(data).hexdigest()}}}, fatal=False)

    # --- price schedule ---
    _, d = req("GET", f"/v1/apps/{app_id}/appPricePoints?filter[territory]=USA&limit=200")
    pp = next((p for p in d["data"] if p["attributes"]["customerPrice"] == m["price_usd"]), None)
    print("price point", pp["id"] if pp else None, m["price_usd"])
    if pp:
        req("POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules",
            "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                "manualPrices": {"data": [{"type": "appPrices", "id": "${price1}"}]}}},
            "included": [{"type": "appPrices", "id": "${price1}",
                "attributes": {"startDate": None},
                "relationships": {"appPricePoint": {
                    "data": {"type": "appPricePoints", "id": pp["id"]}}}}]}, fatal=False)

    # --- availability ---
    st, d = req("GET", f"/v1/apps/{app_id}/appAvailabilityV2", fatal=False)
    if st == 200 and d.get("data"):
        print("availability exists", d["data"]["attributes"])
        req("PATCH", f"/v2/appAvailabilities/{d['data']['id']}",
            {"data": {"type": "appAvailabilities", "id": d["data"]["id"],
                      "attributes": {"availableInNewTerritories": True}}}, fatal=False)
    else:
        _, terr = req("GET", "/v1/territories?limit=200")
        tids = [t["id"] for t in terr["data"]]
        included = [{"type": "territoryAvailabilities", "id": f"${{ta{i}}}",
                     "attributes": {"available": True},
                     "relationships": {"territory": {"data": {"type": "territories", "id": t}}}}
                    for i, t in enumerate(tids)]
        req("POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities",
            "attributes": {"availableInNewTerritories": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}},
                "territoryAvailabilities": {"data": [
                    {"type": "territoryAvailabilities", "id": x["id"]} for x in included]}}},
            "included": included}, fatal=False)

    # --- exclude China mainland (AIGC/security compliance forms block first submission) ---
    chn_id = base64.urlsafe_b64encode(
        json.dumps({"s": app_id, "t": "CHN"}, separators=(",", ":")).encode()
    ).decode().rstrip("=")
    for ver in ("v1", "v2"):
        st2, _ = req("PATCH", f"/{ver}/territoryAvailabilities/{chn_id}",
            {"data": {"type": "territoryAvailabilities", "id": chn_id,
                      "attributes": {"available": False}}}, fatal=False)
        print("CHN exclude", ver, st2)
        if st2 in (200, 201, 204):
            break

    # --- app privacy: data not collected ---
    for path in (f"/v1/apps/{app_id}/dataUsages?limit=50",
                 f"/v1/apps/{app_id}/appDataUsages?limit=50",
                 f"/v1/appDataUsages?filter[app]={app_id}&limit=50"):
        st, d = req("GET", path, fatal=False)
        print("privacy probe", path, st, json.dumps(d)[:800])
        if st == 200:
            if not d.get("data"):
                req("POST", "/v1/appDataUsages", {"data": {"type": "appDataUsages",
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}},
                    fatal=False)
            break

    # --- build: wait VALID, export compliance, attach ---
    build_id = None
    for attempt in range(60):
        _, d = req("GET", f"/v1/builds?filter[app]={app_id}&sort=-uploadedDate&limit=10")
        for b in d["data"]:
            print("build", b["attributes"].get("version"),
                  b["attributes"].get("processingState"), b["id"])
            if b["attributes"].get("processingState") == "VALID":
                build_id = b["id"]; break
        if build_id: break
        print("waiting for build processing..."); time.sleep(30)
    if not build_id:
        raise SystemExit("No VALID build after ~30min")
    req("PATCH", f"/v1/builds/{build_id}", {"data": {"type": "builds", "id": build_id,
        "attributes": {"usesNonExemptEncryption": False}}}, fatal=False)
    req("PATCH", f"/v1/appStoreVersions/{ver_id}/relationships/build",
        {"data": {"type": "builds", "id": build_id}}, fatal=False)

    # --- review detail ---
    contact = {}
    st, d = req("GET", f"/v1/appStoreVersions/{ver_id}/appStoreReviewDetail", fatal=False)
    rd = d.get("data") if st == 200 else None
    if rd:
        print("review detail existing", json.dumps(rd["attributes"])[:800])
        contact = {k: v for k, v in rd["attributes"].items()
                   if k.startswith("contact") and v}
    if len(contact) < 4:
        # borrow account-holder contact from another app's review detail (same account)
        _, apps = req("GET", "/v1/apps?limit=50", fatal=False)
        for other in apps.get("data", []):
            if other["id"] == app_id or len(contact) >= 4: continue
            _, vs = req("GET", f"/v1/apps/{other['id']}/appStoreVersions?limit=3", fatal=False)
            for v in vs.get("data", []):
                st2, rd2 = req("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail",
                               fatal=False)
                if st2 == 200 and rd2.get("data"):
                    c = {k: val for k, val in rd2["data"]["attributes"].items()
                         if k.startswith("contact") and val}
                    if len(c) >= 4:
                        contact = c
                        print("borrowed contact from app", other["id"],
                              {k: ("***" if "Email" in k or "Phone" in k else v)
                               for k, v in c.items()})
                        break
            if len(contact) >= 4: break
    print("contact fields present", sorted(contact.keys()))
    rd_attrs = {"notes": REVIEW_NOTES, "demoAccountRequired": False, **contact}
    if rd:
        req("PATCH", f"/v1/appStoreReviewDetails/{rd['id']}",
            {"data": {"type": "appStoreReviewDetails", "id": rd["id"],
                      "attributes": rd_attrs}}, fatal=False)
    else:
        req("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails",
            "attributes": rd_attrs,
            "relationships": {"appStoreVersion": {
                "data": {"type": "appStoreVersions", "id": ver_id}}}}}, fatal=False)

    if not SUBMIT:
        _, d = req("GET", f"/v1/appStoreVersions/{ver_id}", fatal=False)
        print("PREP ONLY - not submitting. FINAL version state",
              d.get("data", {}).get("attributes"), "build_id", build_id)
        print("PREP READY", SLUG)
        return
    # --- submit ---
    _, d = req("GET", f"/v1/apps/{app_id}/reviewSubmissions?filter[platform]=IOS&limit=10",
               fatal=False)
    subs = d.get("data", [])
    for s in subs:
        print("existing reviewSubmission", s["id"], s["attributes"])
    sub = next((s for s in subs if s["attributes"].get("state") in
                ("READY_FOR_REVIEW", "UNRESOLVED_ISSUES")), None)
    if not sub:
        _, d = req("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        sub = d["data"]
    sub_id = sub["id"]; print("reviewSubmission", sub_id, sub["attributes"])
    st, d = req("GET", f"/v1/reviewSubmissions/{sub_id}/items", fatal=False)
    items = d.get("data", [])
    print("submission items", [(i["id"], i["attributes"]) for i in items])
    if not items:
        req("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver_id}}}}})
    st, d = req("PATCH", f"/v1/reviewSubmissions/{sub_id}",
                {"data": {"type": "reviewSubmissions", "id": sub_id,
                          "attributes": {"submitted": True}}}, fatal=False)
    print("SUBMIT RESULT", st, json.dumps(d)[:2000])
    _, d = req("GET", f"/v1/appStoreVersions/{ver_id}", fatal=False)
    print("FINAL version state", d.get("data", {}).get("attributes"))
    if st not in (200, 201):
        raise SystemExit("Submit PATCH failed - see error body above")

if __name__ == "__main__":
    main()
