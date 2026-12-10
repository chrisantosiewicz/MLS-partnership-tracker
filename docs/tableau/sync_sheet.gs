/**
 * Copies the tracker's published CSV files into this Google Sheet, one tab
 * per file, so Tableau Public (which refreshes Google Sheets sources every 24
 * hours) always shows the latest build.
 *
 * Why a script and not =IMPORTDATA(): IMPORTDATA only re-checks a URL while
 * the spreadsheet is open in a browser, so a sheet nobody opens can go stale.
 * A time-driven Apps Script trigger runs on Google's servers every day
 * whether or not the sheet is open.
 *
 * Setup (docs/TABLEAU_GUIDE.md, step 2):
 *   1. In the Google Sheet: Extensions > Apps Script, paste this file, save.
 *   2. Run syncAll once (grant access when asked). One tab per file appears.
 *   3. Run installDailyTrigger once. The sync then runs daily at about
 *      12:00 UTC, after the site's 09:17 UTC build has published.
 *
 * Boilerplate written by Claude (Dec 4, 2026); nothing here is a skill
 * Chris is claiming.
 */

var BASE_URL = 'https://chrisantosiewicz.github.io/MLS-partnership-tracker/data/';

// Same names as EXPORTS in python/export_tableau.py.
var FILES = [
  'clubs',
  'current_deals',
  'asset_inventory',
  'open_inventory',
  'category_presence',
  'category_penetration',
  'whitespace_opportunities',
  'rate_card',
  'official_partners'
];

function syncAll() {
  var book = SpreadsheetApp.getActiveSpreadsheet();
  var log = [];
  FILES.forEach(function (name) {
    var response = UrlFetchApp.fetch(BASE_URL + name + '.csv', { muteHttpExceptions: true });
    if (response.getResponseCode() !== 200) {
      // Keep yesterday's tab rather than blanking the dashboard.
      log.push(name + ': HTTP ' + response.getResponseCode() + ', kept the old tab');
      return;
    }
    var rows = Utilities.parseCsv(response.getContentText('UTF-8'));
    if (rows.length < 2) {
      log.push(name + ': no data rows, kept the old tab');
      return;
    }
    var sheet = book.getSheetByName(name) || book.insertSheet(name);
    sheet.clearContents();
    sheet.getRange(1, 1, rows.length, rows[0].length).setValues(rows);
    sheet.setFrozenRows(1);
    log.push(name + ': ' + (rows.length - 1) + ' rows');
  });
  var status = book.getSheetByName('_sync_log') || book.insertSheet('_sync_log');
  status.clearContents();
  status.getRange(1, 1, 1, 2).setValues([['last_sync_utc', new Date().toISOString()]]);
  status.getRange(2, 1, log.length, 1).setValues(log.map(function (l) { return [l]; }));
  Logger.log(log.join('\n'));
}

function installDailyTrigger() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'syncAll') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('syncAll').timeBased().everyDays(1).atHour(12).inTimezone('Etc/UTC').create();
}
