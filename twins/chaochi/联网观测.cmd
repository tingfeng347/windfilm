@echo off
setlocal
title Chaochi - HKO
set "CC_OPEN="
if /i "%~1"=="--no-open" set "CC_OPEN=--no-open"
py -3 -c "import sys;sys.exit(sys.version_info[:2] < (3,9))" >nul 2>&1
if not errorlevel 1 (
    py -3 -X utf8 "%~dp0server.py" --port 0 %CC_OPEN%
    goto :done
)
python -c "import sys;sys.exit(sys.version_info[:2] < (3,9))" >nul 2>&1
if not errorlevel 1 (
    python -X utf8 "%~dp0server.py" --port 0 %CC_OPEN%
    goto :done
)
echo This viewer needs Python 3.9+ for live readings. Open index.html for offline access.
pause
exit /b 1
:done
if errorlevel 1 pause
