#!/usr/bin/env -S -- awk -f

BEGIN {
  TEMPLATE = ""
  SECTION = ""
  TXT = ""
  # Arrays: FIELD, WORDS.
  FIELD["Port"] = 0
}

FILENAME == ARGV[1] {
  TEMPLATE = TEMPLATE $0 "\n"
  next
}

/^[[:space:]]*([#;]|$)/ {
  next
}

/^\[/ {
  SECTION = $0
  next
}

SECTION != "[Service]" {
  fail()
}

{
  KEY = $0
  sub(/[[:space:]]*=.*/, "", KEY)
  sub(/^[[:space:]]*/, "", KEY)
  VALUE = $0
  if (! sub(/^[^=]*=[[:space:]]*/, "", VALUE)) {
    fail()
  }
  sub(/[[:space:]]*$/, "", VALUE)
  if (VALUE ~ /[\\"']/) {
    fail()
  }
  if (KEY == "TxtText") {
    if (VALUE == "") {
      TXT = ""
    }
    COUNT = split(VALUE, WORDS, /[[:space:]]+/)
    for (I = 1; I <= COUNT; I++) {
      TXT = TXT "    <txt-record>" xml(WORDS[I]) "</txt-record>\n"
    }
  } else if (KEY ~ /^(Name|Type|Port)$/) {
    FIELD[KEY] = VALUE
  } else {
    fail()
  }
}

END {
  if (FAILED) {
    exit 1
  }
  if (FIELD["Name"] == "" || FIELD["Type"] !~ /^_[^.]+\._(tcp|udp)$/ || FIELD["Port"] !~ /^[0-9]+$/ || FIELD["Port"] + 0 > 65535) {
    fail()
  }
  NAME = FIELD["Name"]
  gsub(/%H/, "", NAME)
  if (NAME ~ /%/) {
    fail()
  }
  gsub(/%H/, "%h", FIELD["Name"])
  FIELD["TxtText"] = TXT
  while (match(TEMPLATE, /\$\{[A-Za-z]+\}/)) {
    printf "%s", substr(TEMPLATE, 1, RSTART - 1)
    KEY = substr(TEMPLATE, RSTART + 2, RLENGTH - 3)
    printf "%s", KEY == "TxtText" ? FIELD[KEY] : xml(FIELD[KEY])
    TEMPLATE = substr(TEMPLATE, RSTART + RLENGTH)
  }
  printf "%s", TEMPLATE
}

function fail()
{
  print(FILENAME ":" FNR ": unsupported or invalid DNS-SD entry: " $0) > "/dev/stderr"
  FAILED = 1
  exit 1
}

function xml(VALUE)
{
  gsub(/&/, "\\&amp;", VALUE)
  gsub(/</, "\\&lt;", VALUE)
  gsub(/>/, "\\&gt;", VALUE)
  return VALUE
}
