#!/bin/bash
# reset a script paused in the Altium debugger after a runtime error, then close the stale editor copies
cd "$(dirname "$0")"
powershell -NoProfile -Command "Start-Process -FilePath 'C:\Program Files\Altium\AD26\X2.EXE' -ArgumentList '-REditScript:Stop'"
sleep 4
./run.sh View.pas CloseScripts 4
