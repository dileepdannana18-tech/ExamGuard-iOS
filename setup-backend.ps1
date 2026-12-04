$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot 'backend')
function Check { if ($LASTEXITCODE -ne 0) { throw "Command failed (exit $LASTEXITCODE)" } }
py -3.11 -m venv .venv; Check
$python = Join-Path $PWD '.venv\Scripts\python.exe'
& $python -m pip install -r requirements.txt; Check
& $python manage.py migrate; Check
& $python manage.py seed_demo; Check
& $python manage.py test; Check
Write-Host 'Backend setup complete. Start: .\.venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000'
