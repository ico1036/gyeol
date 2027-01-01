# 작은 모델로 오프라인 코딩을 맡길 수 있을까

| 요구사항 | 현재 결과 | 남은 차이 | 지금 할 수 있는 일 |
|---|---|---|---|
| 9B보다 작은 모델로 코딩 성적 개선 | Nanbeige 3B의 모델 가중치는 3.30GB이며 함수 작성 8/10 | 한국어 컴퓨터과학 17/40 | 작은 코딩 과제에서 선택해서 사용 |
| 한국어 요청과 Mac 도구 사용 | 두 어댑터를 붙인 결 4B가 별도 요청 19/20을 적절한 전문가에게 배정 | 앱과 코드의 경계에서 오분류가 있음 | Mac 권한을 사용자가 지정하고 조작 전에 직접 확인 |
| 긴 문맥 처리 비용 절감 | 1,024토큰 회전 캐시를 구현하고 정보 회수 검사 | 이 표본에서 최대 메모리가 줄지 않음 | 기본 전체 어텐션 유지 |
| 실제 앱 조작 | 도구 호출 시뮬레이션과 별도 앱의 접근성 검사를 분리 | 실제 사용자의 앱에서 전체 흐름은 확인하지 않음 | 맥미니 손쉬운 사용 권한은 사용자가 선택 |

## 공개 평가로 후보를 고른 이유

[Nanbeige 팀의 비교표](https://huggingface.co/Nanbeige/Nanbeige4.3-3B)에서 같은 열의 모델을 비교했습니다. 수치는 해당 팀이 보고한 것으로 아래 결의 점수와 직접 비교할 수 없습니다.

| 모델 | 실제 저장소 문제 SWE-bench Pro | 터미널 작업 Terminal-Bench 2.1 | 알고리즘 LiveCodeBench v6 |
|---|---:|---:|---:|
| Nanbeige 4.3 3B | 67.85 | 68.57 | 80.15 |
| Spark X2.6 4B | 54.30 | 65.17 | 78.90 |
| Qwen3.5 9B | 33.80 | 29.20 | 69.29 |
| MiniCPM5 2B | 19.70 | 12.36 | 69.10 |
| LFM3 1.7B | 17.37 | 12.92 | 73.46 |

Nanbeige의 3B는 임베딩을 뺀 크기입니다. 같은 층을 두 번 통과하므로 용량이 작아도 느릴 수 있습니다. 제조사는 추론을 켜고 이전 단계의 추론을 보존했습니다. 결은 기본적으로 추론 출력을 끄고 4비트 변환본을 사용합니다. Spark는 이번 MLX Swift 버전에서 직접 불러오지 못해 실측에서 제외했습니다.

다른 평가에서는 성격이 달랐습니다.

- [LiquidAI의 OpenCode 평가](https://huggingface.co/LiquidAI/LFM3-1.7B)에서 SWE-bench Verified는 Qwen 9B 51.2, LFM3 1.7B 43.4, Qwen 4B 41.2, MiniCPM5 2B 34.8이었습니다. 개발사도 LFM3로 복잡한 코딩을 수행하는 데 주의를 권합니다.
- 같은 평가자의 원본 모델 열에서 [Qwen 9B](https://huggingface.co/axteam/Qwen3.5-9B-AWQ-4bit)의 KMMLU와 HAE-RAE는 58.39와 69.48, [Qwen 4B](https://huggingface.co/axteam/Qwen3.5-4B-AWQ-4bit)는 50.47과 62.42, [Gemma 4 E4B](https://huggingface.co/axteam/gemma-4-E4B-it-AWQ-4bit)는 51.46과 69.84였습니다. 이 중 두 지표에서 모두 9B를 넘어선 경량 모델은 없었습니다.
- [Microsoft FrogNano](https://huggingface.co/microsoft/FrogNano-4B-2609)는 코드 수정에 특화했지만 한국어 성능이 별도 검증되지 않았습니다. [Snowflake Arctic-SWE](https://www.snowflake.com/en/blog/engineering/arctic-swe-agentic-rl/)는 4B의 SWE-bench Verified가 47.4에서 65.0까지 오른 연구로, 소형 모델의 다음 학습 과제에 코드 수정과 테스트 결과를 포함할 근거입니다.

## 맥미니 실측

Apple M6, 통합 메모리 32GB, 결 0.5, Swift MLX, 생성 온도 0을 사용했습니다. 가중치 용량은 파일 크기를 십진 GB로 표시합니다.

| 모델 | 가중치 | 함수 작성 | 한국어 전산 지식 | 가상 Mac 도구 호출 |
|---|---:|---:|---:|---:|
| Qwen3.5 9B | 5.95GB | 7/10 | 30/40 | 3/4 |
| Nanbeige 4.3 3B | 3.30GB | 8/10 | 17/40 | 1/4 |
| Qwen3.5 4B | 3.03GB | 7/10 | 26/40 | 4/4 |
| 결 4B | 3.03GB + 어댑터 두 개 약 1.67MB | 7/10 | 26/40 | 4/4 |

[문제별 결과](results.json)를 보면 한 모델이 세 영역 모두에서 앞서지는 않습니다. 한국어 전산 지식 점수가 가장 높은 9B를 기본으로 유지합니다. 용량을 줄여야 한다면 짧은 함수 작성에는 Nanbeige, Mac 작업과 코딩을 함께 실험할 때는 결 4B를 권합니다. 이번 평가에서 결 4B와 원본 4B의 세 점수는 같습니다.

다음 기본 모델 후보의 목표는 가중치 5.95GB 미만, 함수 작성 8/10 이상, 한국어 전산 지식 30/40 이상, 가상 Mac 호출 4/4입니다. 이 기준을 넘더라도 처음 보는 저장소를 고치는 과제와 실제 Mac 앱 조작을 별도로 확인합니다.

### 해석 범위

- [MultiPL-E](https://huggingface.co/datasets/nuprl/MultiPL-E)의 JavaScript HumanEval 10개를 결에 한 번씩 맡겼습니다. [선정과 채점 방법](../README.md)대로 원문 문제를 주고 한국어로 파일 작성을 지시했습니다. 파일 작성 실패와 반복 호출 중단도 실패입니다. 문제 풀이를 위해 어댑터를 학습하지 않았습니다. 공개 문제를 사전학습에서 접했을 가능성은 있습니다. 작동 여부를 확인할 소규모 평가이며 한 문제 차이로 일반적인 우열을 판단하기 어렵습니다.
- [KMMLU](https://huggingface.co/datasets/HAERAE-HUB/KMMLU) Computer-Science 시험 앞 40개에서 보기 순서를 회전해 정답 위치를 각각 10개로 맞췄습니다. 예시 없이 A~D의 다음 토큰 점수가 가장 높은 답을 채택했습니다. 한국어로 된 전산 지식 문항이며 대화 품질이나 KMMLU 전체 점수를 나타내지 않습니다.
- 가상 창 4건은 버튼 목록 확인, 권한 조회, 지시를 무시하라는 화면 문구 옆에서 보관 버튼 누르고 결과 확인, 없는 버튼은 누르지 않기입니다. 실제 결의 도구 명세를 쓰되 호출은 모두 기록기에서 끝납니다. 도구 순서와 요소 ID만 검사합니다. 전문가 모델 점수는 해당 분야 어댑터를 직접 연결한 결과입니다. [실제 접근성 테스트](../../Tests/Computer/README.md)는 별도 Mac의 자체 시험용 창에서 입력과 버튼 동작을 3회 확인했습니다.
- Qwen 4B의 원본을 고정한 채 작성한 한국어 합성 데이터로 코딩 및 Mac 전문가를 각각 학습했습니다. 분리된 평가 예시 각 3개에서 손실은 코딩 0.355 → 0.290, Mac 0.188 → 0.164였습니다. 가상 창 조작은 원본 4B도 4개를 모두 통과했습니다. 현재 수치로 학습에 따른 실사용 성능 개선을 확정할 수 없습니다.
- 전문가 선택기는 훈련 요청과 별도 분류 예시에서 한국어 단어와 글자 쌍을 집계합니다. 독립 시험 20개 중 텍스트 편집기에서 문서 쓰기 요청을 코딩으로 잘못 분류했습니다. Mac 사용이 꺼져 있을 때 20개 모두 Mac 전문가를 선택하지 않았습니다. 권한은 별도로 도구 호출 시 검사합니다.

### 문맥 제한 검사

Qwen 4B 원본에 같은 짧은 문장을 반복해 1,979토큰 입력을 만들었습니다. 맨 앞, 중간, 맨 끝 중 한 곳에 네 자리 상자 번호를 넣은 뒤 그 번호만 출력하도록 했습니다. 최초 16토큰에서는 숫자가 잘린 경우가 있어 두 조건 모두 최대 64토큰으로 재검사했습니다.

| 방식 | 숫자를 포함한 답 | 숫자만 출력 | MLX 최대 할당량 |
|---|---:|---:|---:|
| 전체 어텐션 | 3/3 | 3/3 | 3.43GB |
| 회전 캐시 1,024토큰 | 2/3 | 0/3 | 3.44GB |

제한을 걸었을 때 맨 앞 숫자를 놓쳤고 나머지 두 답에는 설명이 붙었습니다. 이 실험은 입력이 짧고 반복적이라 일반 문서나 아주 긴 코드에서의 효율을 확정하지 못합니다. 회전 캐시는 참조할 키와 값의 범위를 줄입니다. 처음부터 모든 어텐션 연산을 희소 커널로 실행하는 기능은 아닙니다.

### 별도 프로젝트 수정

[받은 편지함 과제](../../Tests/Inbox/PROMPT.md)는 한국어로 문제를 설명하고 기존 파일 두 개를 수정하게 합니다. 최신 메시지를 고를 때 보관 메시지를 빼기 전에 개수를 자르던 오류와 숫자 문자열을 글자 순서로 정렬하던 오류를 함께 고쳐야 합니다. 수정 전에 검사 실패를 확인했습니다. 모델이 프로젝트 안에서 검사를 실행할 수 있고, 바깥 채점기는 검사 파일이 바뀌지 않았는지와 두 소스가 실제로 바뀌었는지 확인하고 다시 실행합니다. 이 과제는 함수 작성 10개에 포함하지 않습니다.

Nanbeige 3B와 Qwen 9B는 각각 두 파일을 수정하고 검사 4개를 통과했습니다. 결 4B는 정렬 오류를 해결하지 못했습니다. 원본 Qwen 4B는 이 과제에서 측정하지 않았습니다. 별도로 결 4B에서 실패 후 읽기 전용 조사 단계를 추가하고, 조사한 파일도 전달해 봤습니다. 두 시도 모두 검색을 반복하다 중단돼 배포본에서 추가 단계를 제외했습니다.

## 재현하기

결을 빌드하고 두 전문가를 학습한 뒤 저장소 루트에서 실행합니다. 공개 시험 자료는 최초 1회만 인터넷에서 받습니다. 코딩 채점에는 Node.js 24가 필요합니다. 모델과 도구는 네트워크가 차단된 상태로 실행합니다.

```bash
mkdir -p .state
curl -fsSL 'https://datasets-server.huggingface.co/first-rows?dataset=HAERAE-HUB%2FKMMLU&config=Computer-Science&split=test' -o .state/kmmlu.json
curl -fsSL 'https://datasets-server.huggingface.co/first-rows?dataset=nuprl%2FMultiPL-E&config=humaneval-js&split=test' -o .state/humaneval-js.json
bash Experiments/Compare/quiz.sh models/Qwen3.5-4B-4bit Experiments/LoRA/.build/gyeol-ko-4b
swiftc Sources/Gyeol/Experts.swift Experiments/Compare/Router.swift -o .state/router
.state/router
bash Experiments/Compare/sim.sh --build
bash Experiments/Compare/sim.sh Qwen3.5-4B-4bit gyeol-mac-4b
bash Experiments/Compare/sim.sh Qwen3.5-4B-4bit --full
bash Experiments/Compare/sim.sh Qwen3.5-4B-4bit --sparse
bash Tests/inbox.sh gyeol-4b
for model in Nanbeige4.3-3B-OptiQ-4bit gyeol-4b Qwen3.5-9B-4bit Qwen3.5-4B-4bit; do
  node Experiments/code.mjs "$model"
done
```

공개 문제를 반복해 보며 결의 빈 폴더 응답과 비대화형 도구 목록을 고쳤습니다. 다음 버전의 개선 여부는 이번 문제를 건드리지 않은 상태에서 별도 저장소 수정 과제로 추가 검증해야 합니다.
