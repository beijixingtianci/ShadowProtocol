# ShadowProtocol
**건국대학교 컴퓨터공학부 졸업프로젝트 결과물**

Python 절차적 레벨 생성(PCG) 파이프라인이 만든 결과를 그대로 읽어, 바로 플레이할 수 있는 잠입 게임입니다.

한국어 | [简体中文](README.zh-CN.md)

---

## 저장소 구조

저장소는 `demo/` 와 `stealth_pcg/` 두 폴더로 나뉩니다.

| 폴더 | 역할 |
|---|---|
| `demo/` | Godot 게임 클라이언트. 씬·스크립트·레벨 JSON·음원·테스트가 모두 여기 있습니다. |
| `stealth_pcg/` | Python 레벨 생성 파이프라인 (문법 → 배치 → 진화 → 시뮬레이션 → 직렬화). |

```
ShadowProtocol/
├── demo/                       # Godot 4.6 프로젝트 — 열어야 할 폴더는 이곳입니다
│   ├── project.godot           # Godot 프로젝트 파일
│   ├── scenes/                 # TitleScreen · StartScreen · Main
│   ├── scripts/                # 플레이어 · 경비 AI · 긴장도 · 음악 · UI · 설정
│   ├── levels/                 # 생성된 level_data.json (게임이 읽는 파일)
│   ├── assets/audio/ogg/       # BGM · 효과음 (OpenGameArt, CC0)
│   ├── tests/                  # Godot 측 테스트 스크립트
│   ├── tools/                  # 플레이테스트 기록 분석 (analyze_playtests.py)
│   ├── export_for_godot.py     # stealth_pcg → level_data.json 변환 스크립트
│   ├── README.md               # 상세 문서 (한국어)
│   ├── README.zh-CN.md         # 상세 문서 (简体中文)
│   └── HOW_TO_RUN.md           # 실행 · 테스트 참가자 안내 (한국어 / 중국어)
└── stealth_pcg/                # Python PCG 패키지
    ├── core/                   # 그래프 · 타입 정의
    ├── grammar/                # 그래프 문법 규칙 (구조 · 속성)
    ├── layout/                 # 공간 배치 및 공유벽 도출
    ├── curves/                 # 긴장도 곡선 · DTW 적합도
    ├── simulation/             # 경비원 이동 · 탐지 시뮬레이션
    ├── evolution/              # 유전 알고리즘 최적화
    ├── export/                 # JSON 직렬화 (schema v2)
    ├── visualization/          # 그래프 · 곡선 시각화
    ├── tests/                  # 파이프라인 단위 테스트
    ├── demo.py                 # 파이프라인 데모
    └── gui.py                  # GUI 생성기
```

---

## 빠른 시작

### 1. 게임 실행

1. Godot 4.6.x 에서 **Import** → `demo/project.godot` 를 선택합니다.
2. 첫 실행 시 리소스 import 가 자동으로 진행됩니다 (수십 초 ~ 1분).
3. **F5** 를 눌러 타이틀 화면이 나타나면 정상입니다.

### 2. 레벨 새로 생성

`demo/` 에서 실행합니다. `export_for_godot.py` 가 한 단계 위의 `stealth_pcg/` 를 자동으로 찾습니다.

```bash
cd demo
python export_for_godot.py --seed 42 --curve double_peak
```

`demo/levels/level_data.json` 이 갱신됩니다. 게임 안의 **임무 시작** 화면에서도 곡선과 파라미터를 골라 같은 과정을 실행할 수 있습니다.

---

## 요구 사항

- Godot **4.6.x** (기준 버전 4.6.2)
- Python **3.12 이상** — 표준 라이브러리만 사용하므로 별도 `pip install` 이 필요 없습니다.

---

## 자세한 문서

- [실행 · 조작 · 테스트 참가자 안내](demo/HOW_TO_RUN.md)
- [상세 문서 (한국어)](demo/README.md)
- [상세 문서 (简体中文)](demo/README.zh-CN.md)
- [Godot–Python 연동 명세](demo/integration_prompt.md)
