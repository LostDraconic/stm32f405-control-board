#!/bin/bash
# Close the Rev A project, reopen it from disk, compile, export the Protel netlist, run the kit checker.
cd "$(dirname "$0")"
./run.sh Netlist.pas CloseProjectOnly 8
powershell -NoProfile -Command "Start-Process -FilePath 'C:\Program Files\Altium\AD26\X2.EXE' -ArgumentList '\"C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PrjPcb\"'"
sleep 10
./run.sh Netlist.pas CompileReport 20
./run.sh Netlist.pas Net14 10
OUT="../Project Outputs for STM32F405_RevA"
cp "$OUT/STM32F405_RevA.NET" ../evidence/G07_STM32F405_RevA_Protel.NET
cp "$OUT/Status Report.Txt" ../evidence/G07_netlist_status_report.txt
tail -6 log_netlist.txt
python ../../check_connectivity.py ../evidence/G07_STM32F405_RevA_Protel.NET | tee ../evidence/G07_check_connectivity_result.txt
