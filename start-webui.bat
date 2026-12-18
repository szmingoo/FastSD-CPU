@echo off
setlocal
set "DEVICE=cpu"
set "GRADIO_SERVER_NAME=127.0.0.1"
set "PATH=%~dp0tools\env\Lib\site-packages\openvino\libs;%PATH%"
pushd "%~dp0tools\source\fastsdcpu-main" || exit /b 1
"%~dp0tools\env\Scripts\python.exe" src\app.py -w
set "FASTSD_EXIT=%errorlevel%"
popd
if not "%FASTSD_EXIT%"=="0" pause
exit /b %FASTSD_EXIT%
