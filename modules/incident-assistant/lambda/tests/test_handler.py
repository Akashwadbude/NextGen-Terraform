"""
File   : modules/incident-assistant/lambda/tests/test_handler.py
Purpose: Offline test of the incident assistant: the cluster, Bedrock and SES are faked.
         fixtures/sns_message.json is real output of the Alertmanager template in
         modules/monitoring (rendered with Go text/template).
Run    : pip install -r requirements.txt && python -m unittest discover -s tests
         (from modules/incident-assistant/lambda)
"""
import json, os, sys, types, unittest
os.environ.update(CLUSTER_NAME="nextgen-nonprod-mec1-eks", CLUSTER_REGION="me-central-1", ENVIRONMENT_LABEL="nonprod-uae",
    BEDROCK_REGION="me-central-1", MODEL_ID="global.anthropic.claude-opus-5-6", FALLBACK_MODEL_ID="global.anthropic.claude-opus-4-8",
    SENDER_EMAIL="eks-alerts@tt.cloud", RECIPIENT_EMAILS="devops-team@tt.cloud", AWS_ACCESS_KEY_ID="test", AWS_SECRET_ACCESS_KEY="test")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "src"))
import handler

class FakeEks:
    def pod(self, ns, name):
        return {"spec": {"nodeName": "ip-10-20-1-5", "containers": [{"name": "payer", "image": "x.dkr.ecr/nextgen/com.tetsh.payer:1.4.2", "resources": {"limits": {"memory": "512Mi"}}}]},
                "status": {"phase": "Running", "containerStatuses": [{"name": "payer", "ready": False, "restartCount": 7,
                    "state": {"waiting": {"reason": "CrashLoopBackOff"}}, "lastState": {"terminated": {"reason": "OOMKilled", "exitCode": 137}}}]}}
    def pods(self, ns): return [{"metadata": {"name": "fileservice-5c-xyz"}, "status": {"phase": "Pending"}}, {"metadata": {"name": "other-1"}, "status": {}}]
    def logs(self, ns, pod, c, n, previous=False):
        return "connecting db password=Sup3rS3cret host=db\nAuthorization: Bearer abc.def.ghi\njava.lang.OutOfMemoryError: Java heap space" if previous else "starting payer 1.4.2"
    def events(self, ns, name=None, limit=20):
        return [{"lastTimestamp": "2026-12-27T08:40:00Z", "type": "Warning", "reason": "BackOff", "message": "Back-off restarting failed container", "involvedObject": {"name": name or "x"}}]

class Block:  # stand-in for a text content block
    type = "text"; text = "Summary: payer is OOMKilled...\nLikely causes: ..."
class Resp:
    stop_reason = "end_turn"; content = [Block()]; model = "global.anthropic.claude-opus-5-6"; usage = {"input_tokens": 1}
sent, prompts = [], []
handler._eks = FakeEks()
handler._claude = types.SimpleNamespace(beta=types.SimpleNamespace(messages=types.SimpleNamespace(create=lambda **kw: prompts.append(kw) or Resp())))
handler._ses = types.SimpleNamespace(send_email=lambda **kw: sent.append(kw))


class IncidentAssistantTest(unittest.TestCase):
    def test_alert_to_email(self):
        global sent, prompts
        msg = open(os.path.join(HERE, "fixtures", "sns_message.json")).read()
        handler.lambda_handler({"Records": [{"Sns": {"Message": msg}}]}, None)
        assert len(sent) == 2, sent
        facts = prompts[0]["messages"][0]["content"]
        assert "Sup3rS3cret" not in facts and "abc.def.ghi" not in facts, facts
        assert "OOMKilled" in facts and "OutOfMemoryError" in facts
        assert "fileservice-5c-xyz" in prompts[1]["messages"][0]["content"]
        assert prompts[0]["model"] == "global.anthropic.claude-opus-5-6" and prompts[0]["output_config"] == {"effort": "medium"}
        # Bedrock failure still emails
        handler._claude = types.SimpleNamespace(beta=types.SimpleNamespace(messages=types.SimpleNamespace(create=lambda **kw: (_ for _ in ()).throw(RuntimeError("boom")))))
        sent.clear(); handler.lambda_handler({"Records": [{"Sns": {"Message": msg}}]}, None)
        assert len(sent) == 2 and "AI analysis unavailable" in sent[0]["Content"]["Simple"]["Body"]["Text"]["Data"]


if __name__ == "__main__":
    unittest.main()
