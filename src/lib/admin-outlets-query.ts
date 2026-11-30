import { queryOptions } from "@tanstack/react-query";
import { adminListOutlets } from "@/lib/admin.functions";

export const adminOutletsQuery = queryOptions({
  queryKey: ["admin", "outlets-list"],
  queryFn: () => adminListOutlets(),
});