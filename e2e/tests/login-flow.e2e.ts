import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';

// The throwaway server and account that with-server.sh creates.
// 10.0.2.2 is the host machine as seen from the Android emulator.
const server = 'http://10.0.2.2:5213';

test('logs in against the test server', async ({ app, screen }) => {
  await app.clearState();
  await app.open();

  // The first fill is refused while the keyboard is still closed. Open it from another
  // field: tapping the one being filled pops up the "Select all" menu.
  await screen.getByPlaceholder('Email address').tap();
  await screen.getByPlaceholder('https://your-site.com').fill(server);
  await screen.getByPlaceholder('Email address').fill('e2e@example.com');
  await screen.getByPlaceholder('Your password').fill('e2e-password');
  await screen.getByRole('button', { name: 'Log in' }).tap();

  // Signed in: the file list, or the app's update dialog if GitHub has a newer release.
  await expect(screen.getByText(/^My files$|^New version/)).toBeVisible({ timeout: 20_000 });
});
