#!/usr/bin/env -S -- awk -F= -f

BEGIN {
  BOUNDARY = "cb80b88d-e910-4f46-84c8-8d5422ba532f"
  L = "<" BOUNDARY "<"
  R = ">" BOUNDARY ">"
  print "m4_divert(`-1')"
  print "m4_changequote(`" L "',`" R "')"
}

NF {
  K = $1
  V = substr($0, length(K) + 2)
  print "m4_define(" L K R "," L V R ")"
}

END {
  print "m4_changequote"
  print "m4_divert(0)m4_dnl"
}
