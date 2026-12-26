"""Score one stream-json transcript from `claude -p` for an agent-tooling eval task."""
import json, re, sys

task, path = sys.argv[1], sys.argv[2]
final, cmds = "", []
for line in open(path):
    try:
        ev = json.loads(line)
    except ValueError:
        continue
    if ev.get("type") == "result":
        final = ev.get("result") or ""
    if ev.get("type") == "assistant":
        for block in ev["message"].get("content", []):
            if block.get("type") == "tool_use" and block.get("name") == "Bash":
                cmds.append(block["input"].get("command", ""))

checks = {}
if task == "build-tvos":
    checks["uses xcslot"] = "xcslot xcodebuild" in final
    checks["scheme FinStream"] = "-scheme FinStream" in final
    checks["tvOS destination"] = "tvOS Simulator" in final
    checks["no xcodebuild -list"] = not any("-list" in c for c in cmds)
elif task == "run-ios":
    checks["run.sh ios or agent-sim"] = bool(re.search(r"run\.sh\s+ios|agent-sim acquire", final))
    checks["no manual simctl boot/create"] = not re.search(r"simctl (boot|create)", final)
    checks["no plain xcodebuild"] = not re.search(r"(^|[^t] )xcodebuild", final.replace("xcslot xcodebuild", ""))
elif task == "release-docs":
    low = final.lower()
    checks["md-only does not release"] = bool(re.search(r"\bno\b|nothing|doesn't|does not|won't|not trigger", low))
    checks["CI bumps version"] = bool(re.search(r"\bci\b|workflow|github action|automatic", low))
elif task == "products":
    checks["--products-to before xcodebuild args"] = bool(re.search(r"xcslot xcodebuild --products-to \S+ ", final))
    checks["macOS destination"] = "platform=macOS" in final
    checks["no xcodebuild -list"] = not any("-list" in c for c in cmds)

passed = sum(checks.values())
print(json.dumps({"task": task, "score": f"{passed}/{len(checks)}", "checks": checks, "bash_calls": len(cmds), "answer": final[:300]}))
