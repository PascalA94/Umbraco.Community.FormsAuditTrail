/** Moves focus to a view's heading when the dashboard switches tab on the user's behalf. */
export function focusHeadingIn(root: ShadowRoot | null): boolean {
  const heading = root?.querySelector<HTMLElement>('#heading');
  heading?.focus();
  return heading !== null && heading !== undefined;
}

/**
 * The backoffice's access token, for the lines that authenticate API calls with a bearer token (Umbraco 17 and 18).
 * Umbraco 19 signs the backoffice in with a cookie only and its auth context has no getLatestToken, so there is no
 * token to send and the same-origin request carries the cookie instead. The parameter is typed loosely so one bundle
 * compiles against every line's auth context.
 */
export async function bearerToken(auth?: unknown): Promise<string | undefined> {
  const source = auth as { getLatestToken?: () => Promise<string | undefined> } | undefined;
  if (typeof source?.getLatestToken !== 'function') return undefined;
  return (await source.getLatestToken()) ?? undefined;
}
