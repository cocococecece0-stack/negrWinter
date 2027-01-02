"""Read-only preflight. No workflow dispatch, cache write or permission changes."""
import argparse
import base64
import hashlib
import json
import re
import subprocess
from urllib.parse import quote

import iphone_cache as cache


REPO = "cocococecece0-stack/negrWinter"
PATH = ".github/workflows/unsigned-ipa.yml"


def api(route):
    data = subprocess.check_output(["gh", "api", "--method", "GET", "repos/"+REPO+route])
    return json.loads(data)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("branch", help="game source and workflow branch, without refs/heads/")
    parser.add_argument("sha", help="exact game commit")
    args = parser.parse_args()
    if not re.fullmatch("[a-f0-9]{40}", args.sha):
        parser.error("full lowercase source SHA required")
    subprocess.run(["git", "check-ref-format", "refs/heads/"+args.branch], check=True)
    remote = api("/branches/"+quote(args.branch,safe=""))
    head = remote["commit"]["sha"]
    ref = "refs/heads/"+args.branch
    repo = api("")
    listing = api("/actions/workflows?per_page=100")
    workflows = {w["path"]:w["state"] for w in listing["workflows"]}
    if listing["total_count"]>len(listing["workflows"]):
        raise SystemExit("Incomplete workflow inventory")
    plan = dict(GITHUB_EVENT_NAME="workflow_dispatch", GITHUB_REF=ref, GITHUB_SHA=head,
                GITHUB_REF_PROTECTED=str(remote["protected"]).lower(), GITHUB_REPOSITORY=REPO,
                GITHUB_WORKFLOW_REF=REPO+"/"+PATH+"@"+ref, EXPECT=args.sha)
    failures = []
    if repo["private"]:
        failures.append("device workflow requires a public repository")
    if workflows.get(PATH)=="active":
        registered=api("/contents/"+PATH+"?ref="+quote(repo["default_branch"],safe=""))
        if hashlib.sha256(base64.b64decode(registered["content"])).hexdigest()!=cache.WORKFLOW_SHA256:
            failures.append("registered workflow differs from reviewed device lane")
    else:
        failures.append("unsigned-ipa.yml not registered and active on the default branch")
    if head!=args.sha:
        failures.append("source and triggering commit differ")
    if not remote["protected"]:
        failures.append("unprotected ref")
    if not cache.trusted(plan) and not failures:
        failures.append("dispatch policy")
    # Read the selected branch, never a workflow on a similarly named wrapper.
    directory = api("/contents/.github/workflows?ref="+head)
    target = next((item for item in directory if item["path"]==PATH), None)
    if remote["name"]!=args.branch or not target:
        failures.append("missing target workflow")
    else:
        blob = api("/git/blobs/"+target["sha"])
        if hashlib.sha256(base64.b64decode(blob["content"])).hexdigest()!=cache.WORKFLOW_SHA256:
            failures.append("target workflow differs from reviewed device lane")
    print(json.dumps(dict(branch=args.branch, head=head, requested=args.sha, default=repo["default_branch"],
                          protected=remote["protected"], blockers=failures), sort_keys=True))
    raise SystemExit(1 if failures else 0)


if __name__=="__main__":
    main()
