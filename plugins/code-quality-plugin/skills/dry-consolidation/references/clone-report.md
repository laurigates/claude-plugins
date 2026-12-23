# DRY Consolidation — jscpd Report Shape

```json
{
  "duplicates": [
    {
      "format": "tsx",
      "kind": "exact",
      "lines": 12,
      "tokens": 84,
      "firstFile":  { "name": "UserList.tsx",  "start": 20, "end": 32 },
      "secondFile": { "name": "OrderList.tsx", "start": 15, "end": 27 }
    }
  ],
  "statistics": { "total": { "clones": 3, "duplicatedLines": 40, "duplicatedTokens": 252, "percentage": 5.1 } }
}
```

`name` is relative to the scanned path: `UserList.tsx` for `jscpd … src`.
