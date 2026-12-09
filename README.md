# 태엽 헌터 (Clockwork Hunter)

태엽 왕국을 배경으로 한 도트 자동 사냥 카이팅 게임. **Godot 4.7** (GDScript, Compatibility 렌더러).

## 실행
1. [Godot 4.7](https://godotengine.org/download) 이상 설치
2. 프로젝트 가져오기 → 이 폴더의 `project.godot` 선택 → 실행(F5)

## 조작
- 공격은 자동. `자동 ON`이면 이동도 자동
- 이동: 드래그(가상 스틱) / WASD · 방향키, 구르기: Shift, 전략 스킬: Q · E · R, 자동 전환: Space

## 구성
| 경로 | 내용 |
|---|---|
| `scripts/game.gd`, `scripts/hunt/` | 사냥(적·보스 패턴, 레벨 업 카드, 전략 스킬, HUD, 결과) |
| `scripts/menu.gd`, `scripts/ui/` | 메뉴, 육성, 장비, 임무, 도감 |
| `scripts/meta.gd` | 저장(`user://save.json`), 육성·장비·임무·해금 |
| `scripts/data.gd` | 직업·스킬·장비 표 |
| `assets/` | 스프라이트, 배경, 아이콘 |
| `web/index.html` | 원본 웹 버전(브라우저에서 바로 실행) |
| `docs/PORTING.md` | 이식 메모 |

폰트: Galmuri11 (`fonts/Galmuri-LICENSE.txt`).

## 아이콘
`icon/icon.png`(프로젝트 아이콘), 안드로이드용 `icon/android_main_192.png` · `android_adaptive_fg_432.png` · `android_adaptive_bg_432.png`.
`python3 tools/make_icon.py`로 다시 만들 수 있습니다. 후보 시안은 `store/`.
