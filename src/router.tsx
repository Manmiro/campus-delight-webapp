import { QueryClient } from "@tanstack/react-query";
import { getGlobalStartContext } from "@tanstack/react-start";
import { createRouter } from "@tanstack/react-router";
import { routeTree } from "./routeTree.gen";

function getRequestCspNonce() {
  try {
    const cspNonce = getGlobalStartContext()?.cspNonce;
    return typeof cspNonce === "string" ? cspNonce : undefined;
  } catch {
    // Router unit tests and client-side construction can happen outside SSR.
    return undefined;
  }
}

export const getRouter = () => {
  const queryClient = new QueryClient();
  const cspNonce = getRequestCspNonce();

  const router = createRouter({
    routeTree,
    context: { queryClient },
    ssr: { nonce: cspNonce },
    scrollRestoration: true,
    defaultPreload: "intent",
    defaultPreloadDelay: 50,
    defaultPreloadStaleTime: 0,
  });

  return router;
};
