@echo off
rem Starts Eye-Shot as a recorded playtest: three steered robots (IRIS, RETINA, CORNEA),
rem hidden observer cameras, and a session log in playtest\current. Host from the menu as usual.
cd /d "%~dp0"
start "" "build\windows\EyeShot.exe" -- --playtest="%~dp0playtest\current"
