#!/bin/bash

RUN_ZK_PATH="./../../sig-pop/target/release/examples/run_zk"

POSEIDON_PROVER_INPUT="../prover_inputs/input_poseidon.txt"
TOKEN_REVOCATION_INPUT="../prover_inputs/token_revocation.txt"

# Saves one line per circuit+action to /tmp/benchmark_data.txt:
#   <action>|<circuit_label>|<median_time>
BENCHMARK_DATA="/tmp/benchmark_data.txt"
> "$BENCHMARK_DATA"

# run_zk prints times with a unit that depends on their size ("478.3ms", "1.2s").
# Convert to milliseconds so the runs can be sorted and the median is correct.
to_ms() {
    awk -v t="$1" 'BEGIN {
        if      (t ~ /ms$/) { sub(/ms$/, "", t); print t }
        else if (t ~ /µs$/) { sub(/µs$/, "", t); print t / 1000 }
        else if (t ~ /ns$/) { sub(/ns$/, "", t); print t / 1000000 }
        else if (t ~ /s$/)  { sub(/s$/,  "", t); print t * 1000 }
    }'
}

# Run run_zk 5 times and return the median wall-clock time in milliseconds.
# Usage: get_median <action> <compute> <input_file>
get_median() {
    local action="$1"
    local compute="$2"
    local input="$3"
    local results=()

    for i in $(seq 1 5); do
        local output
        output=$($RUN_ZK_PATH --action "$action" --compute "$compute" \
                     --proof-impl mirage --aux-input "$input")
        local t
        t=$(echo "$output" | awk 'NR==2 {print $5}')
        results+=("$(to_ms "$t")")
    done

    local sorted=($(printf "%s\n" "${results[@]}" | sort -g))
    echo "${sorted[2]} ms"
}

# ── Prover benchmarks ──────────────────────────────────────────────────────────
cd ../new_pcs_poseidon_offline
median=$(get_median prove pcs-poseidon-preprocess "$POSEIDON_PROVER_INPUT")
echo "Time to gen proof for Derive (t,B): $median"
echo "prover|pcs_poseidon_offline|${median}" >> "$BENCHMARK_DATA"

cd ../token_revoke
median=$(get_median prove non-member "$TOKEN_REVOCATION_INPUT")
echo "Time to gen proof for non-revocation: $median"
echo "prover|token_revoke|${median}" >> "$BENCHMARK_DATA"

cd ../new_pcs_poseidon_online
median=$(get_median prove pcs-poseidon-preprocess "$POSEIDON_PROVER_INPUT")
echo "Time to gen proof for Derive H: $median"
echo "prover|pcs_poseidon_online|${median}" >> "$BENCHMARK_DATA"

# ── Verifier benchmarks ────────────────────────────────────────────────────────
cd ../new_pcs_poseidon_offline
median=$(get_median verify pcs-poseidon-preprocess "$POSEIDON_PROVER_INPUT")
echo "verifier|pcs_poseidon_offline|${median}" >> "$BENCHMARK_DATA"

cd ../token_revoke
median=$(get_median verify non-member "$TOKEN_REVOCATION_INPUT")
echo "verifier|token_revoke|${median}" >> "$BENCHMARK_DATA"

cd ../new_pcs_poseidon_online
median=$(get_median verify pcs-poseidon-preprocess "$POSEIDON_PROVER_INPUT")
echo "verifier|pcs_poseidon_online|${median}" >> "$BENCHMARK_DATA"
