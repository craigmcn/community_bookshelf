module Admin::AuditLogsHelper
  # jsonb stores keys shortest first, so a role change would print "to" before "from"
  def audit_log_details(audit_log)
    details = audit_log.details
    return details.map { |key, value| "#{key}: #{value}" }.join(", ") unless audit_log.action == "update_roles"

    change = details.values_at("from", "to").map { |roles| roles.presence&.join(", ") || "no roles" }.join(" → ")
    [details["email"], change].compact.join(": ")
  end
end
