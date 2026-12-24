import json, sys
from catalog import *
def q(s): return json.dumps(s, ensure_ascii=False).replace('$','\\$')
out=['// GENERADO por scripts/demo/gen_dart.py: catálogo ficticio de la demo web.','// Artistas, títulos, letras, portadas y música son inventados.','','// ignore_for_file: prefer_single_quotes','']
out.append('const demoArtists = <Map<String, Object>>[')
for a in ARTISTS:
    tr=[{'id':f'{a[0]}-{i}','title':t,'secs':SECS[i]} for i,t in enumerate(a[7])]
    out.append(f"  {{'id': {q(a[0])}, 'name': {q(a[1])}, 'style': {q(a[2])}, 'listeners': {q(a[3])}, 'albumId': {q(a[4])}, 'album': {q(a[5])}, 'year': {a[6]}, 'tracks': <Map<String, Object>>[")
    for t in tr: out.append(f"    {{'id': {q(t['id'])}, 'title': {q(t['title'])}, 'secs': {t['secs']}}},")
    out.append('  ]},')
out.append('];\n')
out.append(f'const demoLiked = <String>{q(LIKED)};\n')
out.append('const demoPlaylists = <Map<String, Object>>[')
for p in PLAYLISTS: out.append(f"  {{'id': {q(p[0])}, 'title': {q(p[1])}, 'desc': {q(p[2])}, 'tracks': <String>{q(p[3])}}},")
out.append('];\n')
out.append('const demoMixes = <Map<String, Object>>[')
for p in MIXES: out.append(f"  {{'id': {q(p[0])}, 'title': {q(p[1])}, 'desc': {q(p[2])}, 'tracks': <String>{q(p[3])}}},")
out.append('];\n')
out.append('const demoEssentials = <Map<String, Object>>[')
for p in ESSENTIALS: out.append(f"  {{'id': {q(p[0])}, 'title': {q(p[1])}, 'desc': {q(p[2])}, 'style': {q(p[3])}}},")
out.append('];\n')
out.append('const demoMoods = <Map<String, Object>>[')
for cat,items in MOODS:
    out.append(f"  {{'title': {q(cat)}, 'items': <Map<String, Object>>[")
    for t,params,pls in items: out.append(f"    {{'title': {q(t)}, 'params': {q(params)}, 'playlists': <String>{q(pls)}}},")
    out.append('  ]},')
out.append('];\n')
out.append('const demoLyrics = <String, String>{')
for k,v in LYRICS.items(): out.append(f"  {q(k)}: {q(v)},")
out.append('};')
open(sys.argv[1],'w').write('\n'.join(out)+'\n')
