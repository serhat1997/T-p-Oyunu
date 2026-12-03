@echo off
chcp 65001 >nul
REM Neon Tup - APK uretici (Windows). Cift tiklayin ya da: build_apk.bat --split
where python >nul 2>nul
if %errorlevel%==0 (
  python tools\build_apk.py %*
) else (
  py tools\build_apk.py %*
)
pause
