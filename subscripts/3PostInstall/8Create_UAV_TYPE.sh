#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY_SCRIPT="${SCRIPT_DIR}/DISREGARD/thrust_curve.py"
WORK_DIR="${THRUST_WORK_DIR:-$HOME}"

MASS_VALUES=()
THRUST_VALUES=()
NUM_MOTORS=""

pause_if_interactive() {
  if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
    read -p "Press Enter to continue..."
  fi
}

cleanup() {
  local exit_code=$?
  if [[ "${exit_code}" -ne 0 ]]; then
    echo "Could not generate output file (exit code: ${exit_code})." >&2
    pause_if_interactive
  fi
  exit "${exit_code}"
}

trap cleanup EXIT

ensure_dependencies() {
  local pkg_mgr=""
  if command -v apt-get >/dev/null 2>&1; then
    pkg_mgr="apt"
  elif command -v dnf >/dev/null 2>&1; then
    pkg_mgr="dnf"
  elif command -v yum >/dev/null 2>&1; then
    pkg_mgr="yum"
  elif command -v pacman >/dev/null 2>&1; then
    pkg_mgr="pacman"
  fi

  install_pkg() {
    local pkg="$1"
    if [[ -z "${pkg_mgr}" ]]; then
      return 1
    fi
    case "${pkg_mgr}" in
    apt)
      sudo apt-get update -qq && sudo apt-get install -y -qq "${pkg}"
      ;;
    dnf)
      sudo dnf install -y -q "${pkg}"
      ;;
    yum)
      sudo yum install -y -q "${pkg}"
      ;;
    pacman)
      sudo pacman -Sy --noconfirm "${pkg}"
      ;;
    esac
  }

  if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
    if ! command -v whiptail >/dev/null 2>&1; then
      install_pkg "whiptail"
    fi
  fi

  if ! command -v python3 >/dev/null 2>&1; then
    install_pkg "python3"
  fi

  if ! python3 -c "import numpy, yaml" >/dev/null 2>&1; then
    if command -v pip3 >/dev/null 2>&1; then
      pip3 install --quiet numpy pyyaml
    elif python3 -m pip --version >/dev/null 2>&1; then
      python3 -m pip install --quiet numpy pyyaml
    else
      case "${pkg_mgr}" in
      apt) install_pkg "python3-numpy python3-yaml" ;;
      dnf | yum) install_pkg "python3-numpy python3-yaml" ;;
      pacman) install_pkg "python3-numpy python3-yaml" ;;
      *)
        return 1
        ;;
      esac
    fi
  fi
}

validate_number() {
  local val="$1"
  [[ "${val}" =~ ^-?[0-9]+([.][0-9]+)?$ ]]
}

validate_thrust() {
  local val="$1"
  validate_number "${val}" && awk -v v="${val}" 'BEGIN { exit !(v >= 0.0 && v <= 1.0) }'
}

validate_mass() {
  local val="$1"
  validate_number "${val}" && awk -v v="${val}" 'BEGIN { exit !(v > 0.0) }'
}

format_previous_rows() {
  if [[ "${#MASS_VALUES[@]}" -eq 0 ]]; then
    echo "Previous values: (none yet)"
    return 0
  fi

  local out="Previous values:"
  local i
  for i in "${!MASS_VALUES[@]}"; do
    out+=$'\n'"  $((i + 1)). mass (kg): ${MASS_VALUES[$i]} | thrust(0-1): ${THRUST_VALUES[$i]}"
  done
  printf '%s' "${out}"
}

parse_combined_pair() {
  local raw="$1"
  local normalized
  normalized="$(echo "${raw}" | tr ',;' '  ' | xargs)"

  local parts=()
  read -r -a parts <<<"${normalized}"

  if [[ "${#parts[@]}" -ne 2 ]]; then
    return 1
  fi

  PARSED_MASS="${parts[0]}"
  PARSED_THRUST="${parts[1]}"

  validate_mass "${PARSED_MASS}" && validate_thrust "${PARSED_THRUST}"
}

collect_inputs_non_interactive() {
  if [[ -z "${MASS_LIST:-}" || -z "${THRUST_LIST:-}" || -z "${NUM_MOTORS:-}" ]]; then
    return 1
  fi

  IFS=',' read -r -a MASS_VALUES <<<"${MASS_LIST}"
  IFS=',' read -r -a THRUST_VALUES <<<"${THRUST_LIST}"

  if [[ "${#MASS_VALUES[@]}" -eq 0 || "${#MASS_VALUES[@]}" -ne "${#THRUST_VALUES[@]}" ]]; then
    return 1
  fi

  for i in "${!MASS_VALUES[@]}"; do
    MASS_VALUES[$i]="$(echo "${MASS_VALUES[$i]}" | xargs)"
    THRUST_VALUES[$i]="$(echo "${THRUST_VALUES[$i]}" | xargs)"
    if ! validate_mass "${MASS_VALUES[$i]}"; then
      return 1
    fi
    if ! validate_thrust "${THRUST_VALUES[$i]}"; then
      return 1
    fi
  done

  if ! [[ "${NUM_MOTORS}" =~ ^[1-9][0-9]*$ ]]; then
    return 1
  fi
}

collect_mass_thrust_rows() {
  local row_num=1
  MASS_VALUES=()
  THRUST_VALUES=()

  while true; do
    local pair_input=""
    local prev_text
    prev_text="$(format_previous_rows)"

    while true; do
      if ! pair_input=$(whiptail --title "Step 1: Thrust Measurements (Row ${row_num})" \
        --cancel-button "Cancel" \
        --ok-button "OK" \
        --inputbox "${prev_text}\n\nEnter both values for row ${row_num} as: <mass (kg)> <thrust(0-1)>\nExample: 2.5 0.45  (or 2.5,0.45)" 0 0 "${pair_input:-}" \
        3>&1 1>&2 2>&3); then
        return 1
      fi

      PARSED_MASS=""
      PARSED_THRUST=""
      if parse_combined_pair "${pair_input}"; then
        break
      fi

      whiptail --title "Invalid Input" \
        --msgbox "Enter two valid numbers: mass (kg) > 0 and thrust(0-1) between 0 and 1.\nExample: 2.5 0.45" 0 0
    done

    MASS_VALUES+=("${PARSED_MASS}")
    THRUST_VALUES+=("${PARSED_THRUST}")
    prev_text="$(format_previous_rows)"

    local action=""
    if ! action=$(whiptail --title "Step 1: Row ${row_num} Recorded" \
      --cancel-button "Cancel" \
      --ok-button "Select" \
      --menu "${prev_text}\n\nChoose next action:" 0 0 3 \
      "add" "+ Add another row" \
      "next" "Next (proceed to motor count)" \
      "cancel" "Cancel wizard step" \
      3>&1 1>&2 2>&3); then
      return 1
    fi

    case "${action}" in
    add)
      row_num=$((row_num + 1))
      ;;
    next)
      break
      ;;
    cancel | *)
      return 1
      ;;
    esac
  done
}

collect_num_motors() {
  local prev_text
  prev_text="$(format_previous_rows)"

  while true; do
    local motors_input=""
    if ! motors_input=$(whiptail --title "Step 2: Number of Motors" \
      --cancel-button "Cancel" \
      --ok-button "Next" \
      --inputbox "${prev_text}\n\nEnter number of motors:" 0 0 "${NUM_MOTORS:-4}" \
      3>&1 1>&2 2>&3); then
      return 1
    fi
    motors_input="$(echo "${motors_input}" | xargs)"
    if [[ "${motors_input}" =~ ^[1-9][0-9]*$ ]]; then
      NUM_MOTORS="${motors_input}"
      return 0
    fi
    whiptail --title "Invalid Input" --msgbox "Please enter a positive integer for number of motors." 0 0
  done
}

build_input_yaml() {
  {
    echo "num_motors: ${NUM_MOTORS}"
    echo "mass:"
    for m in "${MASS_VALUES[@]}"; do
      echo "  - ${m}"
    done
    echo "throttle:"
    for t in "${THRUST_VALUES[@]}"; do
      echo "  - ${t}"
    done
  }
}

main() {
  if [[ ! -f "${PY_SCRIPT}" ]]; then
    echo "Could not generate output file." >&2
    return 1
  fi

  ensure_dependencies

  if [[ "${NON_INTERACTIVE_MODE:-0}" -eq 1 ]]; then
    collect_inputs_non_interactive
  else
    collect_mass_thrust_rows
    collect_num_motors
  fi

  mkdir -p "${WORK_DIR}"
  local generated_output="${WORK_DIR}/output.yaml"

  rm -f "${generated_output}" "${WORK_DIR}/tmp.yaml"

  if ! (
    cd "${WORK_DIR}"
    build_input_yaml | python3 "${PY_SCRIPT}" -
  ) >/dev/null 2>&1; then
    if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
      whiptail --title "Error" --msgbox "Could not generate output file." 0 0
    fi
    echo "Could not generate output file." >&2
    return 1
  fi

  if [[ ! -f "${generated_output}" ]]; then
    if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
      whiptail --title "Error" --msgbox "Could not generate output file." 0 0
    fi
    echo "Could not generate output file." >&2
    return 1
  fi

  local file_values
  file_values="$(cat "${generated_output}")"

  if [[ "${NON_INTERACTIVE_MODE:-0}" -eq 1 ]]; then
    printf 'Saved to: %s\n\n%s\n' "${generated_output}" "${file_values}"
  else
    whiptail --title "Generated Output" \
      --scrolltext \
      --msgbox "Saved to: ${generated_output}\n\n${file_values}" 0 0
  fi

  return 0
}

main "$@"
