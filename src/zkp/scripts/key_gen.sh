#!/bin/bash
set -eo pipefail

# Saves one line per circuit to /tmp/keygen_data.txt:
#   <circuit_label>|<final_r1cs_constraint_count>
KEYGEN_DATA="/tmp/keygen_data.txt"
> "$KEYGEN_DATA"

# Relative path to the circ binary — resolved from each circuit directory after cd.
CIRC="./../../sig-pop/target/release/examples/circ"

# Run key generation for one circuit, display output in real-time, and
# extract the post-optimisation R1CS constraint count.
run_setup() {
    local label="$1"
    local circuit_file="$2"
    local tmpf
    tmpf=$(mktemp)

    # tee lets the output stream to the terminal while we also capture it.
    $CIRC --ram true "$circuit_file" r1cs --action setup --proof-impl mirage 2>&1 \
        | tee "$tmpf"

    local r1cs_size
    r1cs_size=$(grep "Final R1cs size:" "$tmpf" | awk '{print $4}' | tail -1 || true)
    echo "${label}|${r1cs_size:-N/A}" >> "$KEYGEN_DATA"
    rm -f "$tmpf"
}

# Key Gen: generate prover and verifier keys for all three circuits.
cd ../new_pcs_poseidon_offline
run_setup "pcs_poseidon_offline" "./pcs_poseidon_offline.zok"

cd ../new_pcs_poseidon_online
run_setup "pcs_poseidon_online" "./pcs_poseidon_online.zok"

cd ../token_revoke
run_setup "token_revoke" "./token_revoke.zok"

cd ..

# Summary: circuit size (R1CS constraints) and key sizes for each circuit.
# file size in bytes -> "12.3 MB" / "4.5 KB"
human_size() {
    wc -c < "$1" | awk '{ if ($1 >= 1000000) printf "%.1f MB", $1 / 1000000; else printf "%.1f KB", $1 / 1000 }'
}

summary_line() {
    local name="$1" label="$2" dir="$3"
    local size
    size=$(grep "^${label}|" "$KEYGEN_DATA" | cut -d'|' -f2)
    printf "%-16s %6s constraints, proving key %s, verifying key %s\n" \
        "$name:" "$size" "$(human_size "$dir/P")" "$(human_size "$dir/V")"
}

echo ""
echo "Circuit sizes:"
summary_line "Derive (t,B)"   "pcs_poseidon_offline" "new_pcs_poseidon_offline"
summary_line "Derive H"       "pcs_poseidon_online"  "new_pcs_poseidon_online"
summary_line "Non-revocation" "token_revoke"         "token_revoke"
