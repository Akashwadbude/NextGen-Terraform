"""
File   : modules/incident-assistant/lambda/src/eks.py
Purpose: Minimal read-only Kubernetes API client for an EKS cluster, standard library only.

How it authenticates (same as `aws eks get-token`):
  1. eks:DescribeCluster gives the API endpoint and the cluster CA certificate.
  2. A presigned STS GetCallerIdentity URL, base64url-encoded with the "k8s-aws-v1."
     prefix, is the bearer token. EKS maps the Lambda's IAM role to Kubernetes through
     the access entry made in ../../main.tf (AmazonEKSViewPolicy, app namespaces only:
     pods, logs and events can be read; Secrets cannot).
"""

import base64
import json
import ssl
import tempfile
import urllib.error
import urllib.parse
import urllib.request

import boto3
from botocore.signers import RequestSigner


class EksClient:
    def __init__(self, cluster_name: str, region: str):
        self.cluster_name = cluster_name
        self.region = region
        self._session = boto3.session.Session(region_name=region)

        cluster = self._session.client("eks").describe_cluster(name=cluster_name)["cluster"]
        self.endpoint = cluster["endpoint"]

        # ssl wants the CA as a file or PEM text; keep it for the life of the container.
        ca_pem = base64.b64decode(cluster["certificateAuthority"]["data"]).decode()
        with tempfile.NamedTemporaryFile("w", suffix=".pem", delete=False) as f:
            f.write(ca_pem)
        self._ssl = ssl.create_default_context(cafile=f.name)

    def _token(self) -> str:
        sts = self._session.client("sts")
        signer = RequestSigner(
            sts.meta.service_model.service_id,
            self.region,
            "sts",
            "v4",
            self._session.get_credentials(),
            self._session.events,
        )
        url = signer.generate_presigned_url(
            {
                "method": "GET",
                "url": f"https://sts.{self.region}.amazonaws.com/?Action=GetCallerIdentity&Version=2011-06-15",
                "body": {},
                "headers": {"x-k8s-aws-id": self.cluster_name},
                "context": {},
            },
            region_name=self.region,
            expires_in=60,
            operation_name="",
        )
        return "k8s-aws-v1." + base64.urlsafe_b64encode(url.encode()).decode().rstrip("=")

    def _get(self, path: str, params: dict | None = None, as_json: bool = True):
        query = ("?" + urllib.parse.urlencode(params)) if params else ""
        req = urllib.request.Request(
            self.endpoint + path + query,
            headers={"Authorization": "Bearer " + self._token(), "Accept": "application/json"},
        )
        with urllib.request.urlopen(req, context=self._ssl, timeout=15) as resp:
            body = resp.read().decode("utf-8", errors="replace")
        return json.loads(body) if as_json else body

    # ---- read-only helpers used by handler.py --------------------------------------

    def pod(self, namespace: str, name: str) -> dict:
        return self._get(f"/api/v1/namespaces/{namespace}/pods/{name}")

    def pods(self, namespace: str) -> list[dict]:
        return self._get(f"/api/v1/namespaces/{namespace}/pods").get("items", [])

    def logs(self, namespace: str, pod: str, container: str, tail_lines: int, previous: bool = False) -> str:
        params = {"container": container, "tailLines": tail_lines, "limitBytes": 64000}
        if previous:
            params["previous"] = "true"
        try:
            return self._get(f"/api/v1/namespaces/{namespace}/pods/{pod}/log", params, as_json=False)
        except urllib.error.HTTPError as e:
            # 400 when there is no previous container, 404 when the pod is gone.
            return f"(no {'previous ' if previous else ''}logs: HTTP {e.code})"

    def events(self, namespace: str, involved_name: str | None = None, limit: int = 20) -> list[dict]:
        params = {"fieldSelector": f"involvedObject.name={involved_name}"} if involved_name else {"fieldSelector": "type=Warning"}
        items = self._get(f"/api/v1/namespaces/{namespace}/events", params).get("items", [])
        items.sort(key=lambda e: e.get("lastTimestamp") or e.get("eventTime") or "", reverse=True)
        return items[:limit]
