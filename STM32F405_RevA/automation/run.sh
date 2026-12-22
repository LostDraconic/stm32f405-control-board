#!/bin/bash
# usage: run.sh Unit.pas Proc [waitsec]
P='C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation'
powershell -NoProfile -Command "Start-Process -FilePath 'C:\Program Files\Altium\AD26\X2.EXE' -ArgumentList ('-RScriptingSystem:RunScript(ProjectName=\"$P\RevA_Automation.PrjScr\"|ProcName=\"$1>$2\")')"
sleep ${3:-8}
