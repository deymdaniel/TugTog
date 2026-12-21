"""Resolve the running TugTog dev VM when Flutter's mDNS discovery stalls."""

import re
import subprocess
import sys

# dns-sd keeps monitoring after the first response. Bound the wait and stop
# once we have both the device port and the corresponding authentication path.
with subprocess.Popen(
    ["dns-sd", "-L", "com.tugtog.tugtog.dev", "_dartVmService._tcp", "local."],
    stdout=subprocess.PIPE,
    text=True,
) as lookup:
    try:
        import signal

        def timeout(*_):
            sys.exit("No TugTog debug service found. Launch the dev app first.")

        signal.signal(signal.SIGALRM, timeout)
        signal.alarm(10)
        port = None
        for line in lookup.stdout:
            endpoint = re.search(r"can be reached at .*:(\d+) ", line)
            if endpoint:
                port = endpoint.group(1)
            auth = re.search(r"authCode=([A-Za-z0-9_=+-]+)", line)
            if port and auth:
                print(f"http://127.0.0.1:{port}/{auth.group(1)}/")
                break
        else:
            sys.exit("Could not resolve the TugTog dev service.")
    finally:
        signal.alarm(0)
        lookup.terminate()
