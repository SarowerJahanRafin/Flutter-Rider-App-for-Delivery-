# PowerShell script to run the FastAPI backend
# Make sure you have activated the virtual environment first!

Write-Host "Starting FastAPI server..." -ForegroundColor Green
Write-Host "Server will be available at http://localhost:8000" -ForegroundColor Cyan
Write-Host "API docs available at http://localhost:8000/docs" -ForegroundColor Cyan
Write-Host ""

uvicorn main:app --reload

