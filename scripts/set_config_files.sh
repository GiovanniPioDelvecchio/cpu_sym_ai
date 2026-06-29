#!/bin/bash

mkdir -p /root/.symai
cat > /root/.symai/symai.config.json << 'EOF'
{
  "NEUROSYMBOLIC_ENGINE_API_KEY": "",
  "NEUROSYMBOLIC_ENGINE_MODEL": "llama",
  "SUPPORT_COMMUNITY": false
}
EOF

cat > /workdir/symai.config.json << 'EOF'
{
  "NEUROSYMBOLIC_ENGINE_API_KEY": "",
  "NEUROSYMBOLIC_ENGINE_MODEL": "llama",
  "SUPPORT_COMMUNITY": false
}
EOF

mkdir /usr/.symai/
cat > /usr/.symai/symai.config.json << 'EOF'
{
  "NEUROSYMBOLIC_ENGINE_API_KEY": "",
  "NEUROSYMBOLIC_ENGINE_MODEL": "llama",
  "SUPPORT_COMMUNITY": false
}
EOF

echo "Done"