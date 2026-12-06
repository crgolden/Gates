import * as io from './stryker-upload.io.mjs';

const oneLine = (text) => String(text).replace(/[\r\n]+/g, ' ');

async function upload([reportPath, project, version], apiKey) {
  if (!reportPath || !project || !version) {
    io.writeError('usage: node upload-stryker-report.mjs <mutation-report.json> <project> <version>');
    return 2;
  }
  if (!apiKey?.trim()) {
    io.writeError('STRYKER_DASHBOARD_API_KEY is not in the environment');
    return 2;
  }
  const url = `https://dashboard.stryker-mutator.io/api/reports/${project.split('/').map(encodeURIComponent).join('/')}/${encodeURIComponent(version)}`;
  const response = await io.putReport(url, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', 'X-Api-Key': apiKey },
    body: await io.readReport(reportPath),
  });
  const answer = await response.text();
  if (!response.ok) {
    io.writeError(`the dashboard answered ${response.status} for ${oneLine(url)}: ${oneLine(answer)}`);
    return 1;
  }
  io.writeOut(`uploaded ${oneLine(reportPath)} to ${oneLine(url)}: ${response.status} ${oneLine(answer)}`);
  return 0;
}

process.exitCode = await upload(process.argv.slice(2), process.env.STRYKER_DASHBOARD_API_KEY);
