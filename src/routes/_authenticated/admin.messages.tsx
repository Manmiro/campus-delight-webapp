import { createFileRoute } from "@tanstack/react-router";
import { DashboardMessages } from "@/components/dashboard-messages";

export const Route = createFileRoute("/_authenticated/admin/messages")({
  component: AdminMessages,
  head: () => ({
    meta: [
      { title: "Messages — Campus Delight HQ" },
      { name: "description", content: "Message all or individual Campus Delight outlets from headquarters." },
    ],
  }),
});

function AdminMessages() {
  return <DashboardMessages mode="hq" />;
}
