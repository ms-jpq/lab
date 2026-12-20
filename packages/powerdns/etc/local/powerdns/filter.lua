local ANSWER = 1
local home = newDN "home.arpa."
local private = newNMG()

private:addMasks { "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "fc00::/7" }
private:addMasks { "::ffff:10.0.0.0/104", "::ffff:172.16.0.0/108", "::ffff:192.168.0.0/112" }

function postresolve(dq)
  local records = dq:getRecords()
  local kept = {}
  for _, rr in ipairs(records) do
    if
      rr.place ~= ANSWER
      or (rr.type ~= pdns.A and rr.type ~= pdns.AAAA)
      or rr.name == home
      or not rr.name:isPartOf(home)
      or private:match(newCA(rr:getContent()))
    then
      table.insert(kept, rr)
    end
  end
  if #kept == #records then
    return false
  end
  dq:setRecords(kept)
  return true
end
