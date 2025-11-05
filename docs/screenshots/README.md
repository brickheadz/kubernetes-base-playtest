# Screenshots

This directory contains screenshots of the application.

## To add screenshots:

1. Access the application at http://localhost:8080
2. Take a screenshot of the HTML interface
3. Save it as `html-output.png` in this directory

## Screenshot Guidelines

- **Format**: PNG (preferred) or JPG
- **Resolution**: At least 1280x720
- **Content**: Should show the complete application interface including:
  - Instance ID
  - MySQL connection status and recent checks
  - Redis connection status and recent checks

## Files

- `html-output.png` - Screenshot of the HTML interface (to be added)

## Creating the Screenshot

**On Windows/WSL:**
```bash
# Access the application in your browser
# http://localhost:8080

# Use Windows Snipping Tool (Win + Shift + S) or your preferred screenshot tool
# Save as: docs/screenshots/html-output.png
```

**On Linux/macOS:**
```bash
# Use your preferred screenshot tool
# Or use a headless browser for automated screenshots:
# npm install -g puppeteer
# node generate-screenshot.js
```
