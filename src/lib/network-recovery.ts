/** Retry only safe reads interrupted by a transport failure. */
export async function recoverNetworkRead<T>(read: () => Promise<T>): Promise<T> {
  for (let attempt = 0; ; attempt += 1) {
    try {
      return await read();
    } catch (error) {
      const interrupted = error instanceof TypeError &&
        /failed to fetch|networkerror|network request failed|load failed/i.test(error.message);
      if (!interrupted || attempt >= 2) throw error;
      await new Promise((resolve) => setTimeout(resolve, 500 * (attempt + 1)));
    }
  }
}