// Script to generate screenshots automatically using Puppeteer
// Install: npm install puppeteer
// Run: node docs/screenshots/generate-screenshot.js

const puppeteer = require('puppeteer');
const path = require('path');

(async () => {
  const browser = await puppeteer.launch();
  const page = await browser.newPage();
  
  // Set viewport
  await page.setViewport({
    width: 1440,
    height: 900,
    deviceScaleFactor: 2,
  });
  
  console.log('Navigating to http://localhost:8080...');
  await page.goto('http://localhost:8080', {
    waitUntil: 'networkidle2',
  });
  
  // Wait for content to load
  await page.waitForSelector('.container');
  
  // Take screenshot
  const screenshotPath = path.join(__dirname, 'html-output.png');
  await page.screenshot({
    path: screenshotPath,
    fullPage: true,
  });
  
  console.log(`Screenshot saved to: ${screenshotPath}`);
  
  await browser.close();
})();
