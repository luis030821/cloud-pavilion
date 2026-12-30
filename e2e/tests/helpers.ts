import type { test } from '@e2e-dev/mobile';

type Fixtures = Parameters<Parameters<typeof test>[1]>[0];

// The throwaway server and account that with-server.sh creates.
// 10.0.2.2 is the host machine as seen from the Android emulator.
const server = 'http://10.0.2.2:5213';

export async function logIn({ app, screen }: Pick<Fixtures, 'app' | 'screen'>) {
  await app.clearState();
  await app.open();

  // The first fill is refused while the keyboard is still closed. Open it from another
  // field: tapping the one being filled pops up the "Select all" menu.
  await screen.getByPlaceholder('Email address').tap();
  await screen.getByPlaceholder('https://your-site.com').fill(server);
  await screen.getByPlaceholder('Email address').fill('e2e@example.com');
  await screen.getByPlaceholder('Your password').fill('e2e-password');
  await screen.getByRole('button', { name: 'Log in' }).tap();
}
