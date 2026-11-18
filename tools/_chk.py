import io, re
s = io.open('scripts/hand3d.gd', encoding='utf-8').read()
# 找 signf / absi 是否用错（Godot 有 signf、absi）
print('signf', s.count('signf'), 'absi', s.count('absi'))
i = s.index('func _relayout_with_spread')
print(s[i:i+900])
