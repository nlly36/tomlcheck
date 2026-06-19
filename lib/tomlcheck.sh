# shellcheck shell=bash

tomlcheck_file=''
tomlcheck_line=0

tomlcheck_trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}
  s=${s%"${s##*[![:space:]]}"}
  printf '%s' "$s"
}

tomlcheck_strip_comment() {
  local line=$1 out='' quote='' escaped=0 ch i
  for ((i = 0; i < ${#line}; i++)); do
    ch=${line:i:1}
    if ((escaped)); then
      out+=$ch
      escaped=0
      continue
    fi
    if [[ $ch == '\' && $quote == '"' ]]; then
      out+=$ch
      escaped=1
      continue
    fi
    if [[ -n $quote ]]; then
      out+=$ch
      if [[ $ch == "$quote" ]]; then
        quote=''
      fi
      continue
    fi
    if [[ $ch == '\"' ]]; then
      quote=$ch
      out+=$ch
      continue
    fi
    if [[ $ch == "'" ]]; then
      quote=$ch
      out+=$ch
      continue
    fi
    if [[ $ch == '#' ]]; then
      break
    fi
    out+=$ch
  done
  printf '%s' "$out"
}

tomlcheck_key_part_ok() {
  local p=$1
  if [[ $p == '\"'*'\"' ]]; then
    return 0
  fi
  if [[ $p == "'"*"'" ]]; then
    return 0
  fi
  if [[ $p =~ ^[A-Za-z0-9_-]+$ ]]; then
    return 0
  fi
  return 1
}

tomlcheck_normalize_key() {
  local raw part='' out='' quote='' ch i normalized
  raw=$(tomlcheck_trim "$1")
  [[ -z $raw ]] && return 1
  for ((i = 0; i < ${#raw}; i++)); do
    ch=${raw:i:1}
    if [[ -n $quote ]]; then
      part+=$ch
      if [[ $ch == "$quote" ]]; then
        quote=''
      fi
      continue
    fi
    if [[ $ch == '\"' ]]; then
      quote=$ch
      part+=$ch
      continue
    fi
    if [[ $ch == "'" ]]; then
      quote=$ch
      part+=$ch
      continue
    fi
    if [[ $ch == '.' ]]; then
      part=$(tomlcheck_trim "$part")
      [[ -z $part ]] && return 1
      tomlcheck_key_part_ok "$part" || return 1
      normalized=$part
      if [[ $normalized == '\"'*'\"' || $normalized == "'"*"'" ]]; then
        normalized=${normalized:1:${#normalized}-2}
      fi
      out+=$normalized$'\x1f'
      part=''
      continue
    fi
    part+=$ch
  done
  [[ -n $quote ]] && return 1
  part=$(tomlcheck_trim "$part")
  [[ -z $part ]] && return 1
  tomlcheck_key_part_ok "$part" || return 1
  normalized=$part
  if [[ $normalized == '\"'*'\"' || $normalized == "'"*"'" ]]; then
    normalized=${normalized:1:${#normalized}-2}
  fi
  out+=$normalized
  printf '%s' "$out"
}

tomlcheck_value_ok() {
  local v
  v=$(tomlcheck_trim "$1")
  [[ -z $v ]] && return 1
  if [[ $v == '\"'*'\"' ]]; then
    return 0
  fi
  if [[ $v == "'"*"'" ]]; then
    return 0
  fi
  [[ $v == true || $v == false ]] && return 0
  [[ $v =~ ^[+-]?[0-9]+(_[0-9]+)*$ ]] && return 0
  [[ $v =~ ^[+-]?([0-9]+(_[0-9]+)*)?\.[0-9]+(_[0-9]+)*([eE][+-]?[0-9]+)?$ ]] && return 0
  [[ $v =~ ^[+-]?[0-9]+(_[0-9]+)*[eE][+-]?[0-9]+$ ]] && return 0
  local date_re='^[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt ][0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?([Zz]|[+-][0-9]{2}:[0-9]{2})?)?$'
  local time_re='^[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?$'
  [[ $v =~ $date_re ]] && return 0
  [[ $v =~ $time_re ]] && return 0
  [[ $v == \[*\] ]] && return 0
  [[ $v == \{*\} ]] && return 0
  return 1
}

tomlcheck_report() {
  printf '%s:%d: %s\n' "$tomlcheck_file" "$tomlcheck_line" "$1" >&2
}

tomlcheck_validate_file() {
  local file=$1
  local line line_no=0 table='' stripped key value norm seen_key
  declare -A seen=()
  declare -A array_counts=()
  tomlcheck_file=$file
  while IFS= read -r line || [[ -n $line ]]; do
    line_no=$((line_no + 1))
    tomlcheck_line=$line_no
    line=${line%$'\r'}
    stripped=$(tomlcheck_strip_comment "$line")
    stripped=$(tomlcheck_trim "$stripped")
    [[ -z $stripped ]] && continue
    if [[ $stripped =~ ^\[\[(.+)\]\]$ ]]; then
      norm=$(tomlcheck_normalize_key "${BASH_REMATCH[1]}") || {
        tomlcheck_report 'invalid array table'
        return 1
      }
      array_counts[$norm]=$(( ${array_counts[$norm]:-0} + 1 ))
      table="array:${norm}#${array_counts[$norm]}"
      continue
    fi
    if [[ $stripped =~ ^\[(.+)\]$ ]]; then
      norm=$(tomlcheck_normalize_key "${BASH_REMATCH[1]}") || {
        tomlcheck_report 'invalid table'
        return 1
      }
      table="table:${norm}"
      continue
    fi
    if [[ $stripped != *=* ]]; then
      tomlcheck_report 'expected key = value'
      return 1
    fi
    key=${stripped%%=*}
    value=${stripped#*=}
    norm=$(tomlcheck_normalize_key "$key") || {
      tomlcheck_report 'invalid key'
      return 1
    }
    if ! tomlcheck_value_ok "$value"; then
      tomlcheck_report 'invalid value'
      return 1
    fi
    seen_key="${table}"$'\x1e'"${norm}"
    if [[ -n ${seen[$seen_key]+x} ]]; then
      tomlcheck_report "duplicate key: $(tomlcheck_trim "$key")"
      return 1
    fi
    seen[$seen_key]=$line_no
  done < "$file"
  return 0
}
