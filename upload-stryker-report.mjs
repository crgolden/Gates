import * as io from './stryker-upload.io.mjs';

const USAGE = 'usage: node upload-stryker-report.mjs <mutation-report.json> <project> <version>';
const NO_API_KEY = 'STRYKER_DASHBOARD_API_KEY is not in the environment';
const UPLOAD_METHOD = 'PUT';
const CONTENT_TYPE_HEADER = 'Content-Type';
const API_KEY_HEADER = 'X-Api-Key';
const REPORT_CONTENT_TYPE = 'application/json';
const ARGUMENTS_START = 2;
const SUCCEEDED = 0;
const FAILED = 1;
const MISUSED = 2;

const oneLine = (text) => String(text).replace(/[\r\n]+/g, ' ');

async function upload([reportPath, project, version], apiKey) {
  if (!reportPath || !project || !version) {
    io.writeError(USAGE);
    return MISUSED;
  }
  if (!apiKey?.trim()) {
    io.writeError(NO_API_KEY);
    return MISUSED;
  }
  const url = `https://dashboard.stryker-mutator.io/api/reports/${project.split('/').map(encodeURIComponent).join('/')}/${encodeURIComponent(version)}`;
  const response = await io.putReport(url, {
    method: UPLOAD_METHOD,
    headers: { [CONTENT_TYPE_HEADER]: REPORT_CONTENT_TYPE, [API_KEY_HEADER]: apiKey },
    body: await io.readReport(reportPath),
  });
  const answer = await response.text();
  if (!response.ok) {
    io.writeError(`the dashboard answered ${response.status} for ${oneLine(url)}: ${oneLine(answer)}`);
    return FAILED;
  }
  io.writeOut(`uploaded ${oneLine(reportPath)} to ${oneLine(url)}: ${response.status} ${oneLine(answer)}`);
  return SUCCEEDED;
}

process.exitCode = await upload(process.argv.slice(ARGUMENTS_START), process.env.STRYKER_DASHBOARD_API_KEY);
