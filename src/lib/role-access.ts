import { getMyRole } from "@/lib/roles.functions";
import { recoverNetworkRead } from "@/lib/network-recovery";

// Never substitute cached privileges for an authorized server read.
export const getMyRoleWithRecovery = () => recoverNetworkRead(() => getMyRole());