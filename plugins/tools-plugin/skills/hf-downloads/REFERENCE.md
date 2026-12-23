# Hugging Face Downloads — Reference

Supporting scripts for the `hf-downloads` skill. Loaded on demand.

## Real Download-Access Probe (Gated Repos)

`api.model_info(<gated-repo>)` returns repo metadata regardless of whether the
token can download the actual files, so it is **not** a reliable access probe.
HEAD the resolved file URL with the token — a `200` (with a `Content-Length` in
GB) confirms real download access; a `401`/`403` means the token is stale or the
account never accepted the gate.

```sh
python -c "
import urllib.error, urllib.request
from huggingface_hub import get_token   # HfFolder was removed in 1.0
token = get_token()
url = 'https://huggingface.co/<repo>/resolve/main/<file>'
req = urllib.request.Request(url, method='HEAD')
req.add_header('Authorization', f'Bearer {token}')
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        print(f'{r.status} {int(r.headers.get(\"Content-Length\",0))/1e9:.2f} GB')
except urllib.error.HTTPError as e:
    print(f'{e.code} {e.reason}')
"
```

If the <https://huggingface.co/settings/gated-repos> page shows `Accepted` but
this HEAD returns `401`/`403`, regenerate the token at
<https://huggingface.co/settings/tokens>, `hf auth login` with the new token, and
make sure the login ran with the same `HF_HOME` as the download.

## Exact Size Before a Download

`hf download <repo> <file> --dry-run` prints a rounded size. For the byte count
to compare with `stat` afterwards:

```sh
python3 -c "
from huggingface_hub import get_hf_file_metadata, hf_hub_url
print(get_hf_file_metadata(hf_hub_url('<repo>', '<file>')).size)
"
```

## Post-Download Size Verification

After a background download completes, verify each file's on-disk size against
that byte count before trusting the transfer:

```sh
stat -c '%s' /destination/<file>   # macOS: stat -f '%z'
```

A `hf download` exit code of 1 with the `.safetensors` files present at full size
usually means the **post-download cache cleanup** ran out of root disk, not that
the transfer itself failed — verify sizes before re-downloading.
