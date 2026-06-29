"""SymbolicAI .map() demo on a local llama.cpp model served by symserver.

Prereqs: config with NEUROSYMBOLIC_ENGINE_MODEL="llama" + symserver running.

IMPORTANT: pass stop=None on every call. SymbolicAI injects an empty-string
stop sequence by default; llama_cpp.server matches it immediately and returns
empty output. stop=None overrides it.
"""

from symai import Symbol


def main():
    S = Symbol(['apple', 'banana', 'cherry', 'cat', 'dog'])
    result = S.map('convert all fruits to vegetables', max_tokens=256, stop=None)
    print(result.value)


if __name__ == "__main__":
    main()