const stopped = {
  data: {"subject":"Maintenance Report - Sat 12 Dec 2026","period":"Sat 12 Dec 2026 04:00:00 AM EST","duration":"N/A","summary":"The SnapRAID script stopped during preprocessing because the previous sync did not complete. No diff, sync, scrub or SMART check ran, so parity is out of date.","file_changes":{"added":0,"deleted":0,"moved":0,"updated":0,"equal":0,"copied":0},"warnings":[],"disk_health":[],"fail_probability_overall":null,"major_problems":[{"category":"job_status","message":"The script stopped before syncing: \"Stopping the script because the previous SnapRAID sync did not complete correctly.\""}]},
  parsed: {"start_time":"Sat 12 Dec 2026 04:00:00 AM EST","end_time":null,"duration":null,"job_statuses":{"sync":{"ran":false,"success":false,"skipped":false}},"fail_probability_overall":null,"stopped":true,"stop_reason":"Stopping the script because the previous SnapRAID sync did not complete correctly."},
  memory: {}
};
const julyDisks = [
  {"disk":"d2","device":"/dev/sde","model_or_serial":"<D2_SERIAL>","temp_c":37,"power_on_days":1303,"error_count":null,"fail_probability":4,"judgment":"ok","comment":"Disk health is good. No errors reported."},
  {"disk":"d3","device":"/dev/sdd","model_or_serial":"<D3_SERIAL>","temp_c":38,"power_on_days":778,"error_count":null,"fail_probability":4,"judgment":"ok","comment":"Disk health is good. No errors reported."},
  {"disk":"d4","device":"/dev/sdb","model_or_serial":"<D4_SERIAL>","temp_c":36,"power_on_days":680,"error_count":1,"fail_probability":4,"judgment":"warn","comment":"Disk reported 1 error. Monitor closely for further issues."},
  {"disk":"parity","device":"/dev/sda","model_or_serial":"<PARITY_SERIAL>","temp_c":37,"power_on_days":680,"error_count":null,"fail_probability":4,"judgment":"ok","comment":"Disk health is good. No errors reported."}
];
const july = {
  data: {"subject":"SnapRAID Report - Disk D4 Error & Overall Failure Probability 17%","period":"Thu, 23 Jul 2026, 04:00 AM EDT to 05:31 AM EDT","duration":"1hrs 31min 18sec","summary":"The SnapRAID synchronization completed successfully in 1 hour, 31 minutes, and 18 seconds. There were 21 files added, 5 deleted, and 1 updated. Disk d4 reported 1 error during the SMART check. The estimated overall probability of one or more disks failing in the next year is 17%.","file_changes":{"added":21,"deleted":5,"moved":0,"updated":1,"equal":205145,"copied":0},"warnings":[],"disk_health":julyDisks,"fail_probability_overall":17,"major_problems":[{"category":"disk_health","message":"Disk d4 (/dev/sdb, <D4_SERIAL>) reported 1 SMART error. Consider monitoring closely or replacement."},{"category":"disk_health","message":"The estimated overall probability of one or more disks failing in the next year is 17%. Consider proactive disk replacements or increased monitoring."}]},
  parsed: {"start_time":"Thu 23 Jul 2026 04:00:00 AM EDT","end_time":"Thu 23 Jul 2026 05:31:18 AM EDT","duration":"1hrs 31min 18sec","job_statuses":{"sync":{"ran":true,"success":true,"skipped":false}},"fail_probability_overall":17,"stopped":false},
  memory: {}
};
const okDisks = julyDisks.map(d => ({...d, error_count: 0, judgment: 'ok', temp_c: d.temp_c - 1, power_on_days: d.power_on_days + 150, fail_probability: 3}));
const good = {
  data: {"subject":"SnapRAID: Maintenance Success (9% Annual Disk Failure Risk)","duration":"1hrs 4min 12sec","summary":"Sync and scrub finished in about an hour. 12 files were added and 2 updated. All four disks look healthy, and the chance that one fails this year is 9%.","file_changes":{"added":12,"deleted":0,"moved":3,"updated":2,"equal":205310,"copied":0},"warnings":[],"disk_health":okDisks,"fail_probability_overall":9,"major_problems":[]},
  parsed: {"start_time":"Mon 21 Dec 2026 04:00:00 AM EST","end_time":"Mon 21 Dec 2026 05:04:12 AM EST","duration":"1hrs 4min 12sec","job_statuses":{"sync":{"ran":true,"success":true,"skipped":false}},"fail_probability_overall":9,"stopped":false},
  memory: {}
};
const stoppedLater = JSON.parse(JSON.stringify(stopped));
stoppedLater.parsed.start_time = 'Tue 22 Dec 2026 04:00:00 AM EST';
stoppedLater.memory = { lastSync: 'Mon 21 Dec 2026 05:04:12 AM EST', lastSmart: { at: 'Mon 21 Dec 2026 04:00:00 AM EST', disks: okDisks } };
module.exports = { stopped, july, good, stoppedLater };
