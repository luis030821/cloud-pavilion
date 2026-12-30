import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';

// The throwaway server and account that with-server.sh creates.
// 10.0.2.2 is the host machine as seen from the Android emulator.
const server = 'http://10.0.2.2:5213';

test('logs in against the test server', async ({ app, screen }) => {
  await app.clearState();
  await app.open();

  await screen.getByPlaceholder('https://your-site.com').tap();
  await screen.getByPlaceholder('https://your-site.com').fill(server);
  await screen.getByPlaceholder('Email address').fill('e2e@example.com');
  await screen.getByPlaceholder('Your password').fill('e2e-password');
  await screen.getByRole('button', { name: 'Log in' }).tap();

  await expect(screen.getByPlaceholder('Your password')).toBeHidden();
  await new Promise((r) => setTimeout(r, 4000));
  await expect(screen.getByText('__nothing__')).toBeVisible();
});

