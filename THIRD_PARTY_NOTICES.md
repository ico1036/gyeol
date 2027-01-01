# Third-party notices

이 문서는 [Gyeol의 Swift 소스](Sources/Gyeol/)를 빌드하는 데 쓰는 외부 구성 요소와 별도 모델의 출처를 기록합니다. 소스 배포본에는 실행 파일, 컴파일된 Metal 라이브러리, SwiftPM의 `.build/` 폴더, 모델 가중치와 토크나이저 파일을 포함하지 않습니다. 각 저작권과 라이선스는 해당 구성 요소에 적용됩니다.

## Swift 패키지

[Package.swift](Package.swift)는 MLX Swift, MLX Swift LM과 Swift Transformers를 직접 참조합니다. 아래 목록은 [Package.resolved](Package.resolved)에 기록된 직접 및 간접 의존성을 포함합니다. 각 링크는 해당 버전에 고정된 원문으로 연결됩니다. 빌드용 패키지도 포함하므로 실행 파일에 포함되는 라이브러리 목록과는 차이가 있습니다.

| 패키지 | 버전 | 라이선스와 고지 |
| --- | --- | --- |
| EventSource | 1.6.1 | [MIT](https://github.com/mattt/EventSource/blob/c3c9534a38895f13a6fd929ea18619c97f889631/LICENSE.md) |
| mlx-swift | 0.33.1 | [MIT](https://github.com/ml-explore/mlx-swift/blob/4838dd67987ffb10bfa75005cdf5f8766171d3e8/LICENSE) |
| mlx-swift-lm | 3.33.0 | [MIT](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/LICENSE) |
| swift-asn1 | 1.8.1 | [Apache-2.0](https://github.com/apple/swift-asn1/blob/298eca20ac3bff311aea140d21ee221f1cc04460/LICENSE.txt) · [NOTICE](https://github.com/apple/swift-asn1/blob/298eca20ac3bff311aea140d21ee221f1cc04460/NOTICE.txt) |
| swift-collections | 1.7.8 | [Apache-2.0 WITH Swift-exception](https://github.com/apple/swift-collections/blob/c423e344e9d88520855da70b8e51c38624895e8b/LICENSE.txt) |
| swift-crypto | 5.4.0 | [Apache-2.0](https://github.com/apple/swift-crypto/blob/df01f95c89b1e93435419ed15ffd51c9d98293db/LICENSE.txt) · [NOTICE](https://github.com/apple/swift-crypto/blob/df01f95c89b1e93435419ed15ffd51c9d98293db/NOTICE.txt) |
| swift-huggingface | 1.0.4 | [Apache-2.0](https://github.com/huggingface/swift-huggingface/blob/e0bd24cc1f9ea189dd345a6aaf597926b1460d11/LICENSE) |
| swift-jinja | 3.6.0 | [Apache-2.0](https://github.com/huggingface/swift-jinja/blob/81ca063d3717d3d0394b8763c5c8aaa3a429242c/LICENSE) |
| swift-numerics | 1.1.1 | [Apache-2.0 WITH Swift-exception](https://github.com/apple/swift-numerics/blob/0c0290ff6b24942dadb83a929ffaaa1481df04a2/LICENSE.txt) |
| swift-syntax | 603.0.2 | [Apache-2.0 WITH Swift-exception](https://github.com/swiftlang/swift-syntax/blob/79e4b74a295b6eb74a8b585e3a39d29e70c1dbd1/LICENSE.txt) |
| swift-transformers | 1.4.1 | [Apache-2.0](https://github.com/huggingface/swift-transformers/blob/5d8d5079ebe2b032dca892239d9b76201e5f9751/LICENSE) |
| yyjson | 0.13.0 | [MIT](https://github.com/ibireme/yyjson/blob/6447536015f3d600f3d65323b10976103b337ca7/LICENSE) |

## 연동 코드와 GPU 라이브러리

[Engine.swift](Sources/Gyeol/Engine.swift)의 `Loader`와 `Bridge`는 MLX Swift LM의 [TokenizerLoader](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/Libraries/MLXLMCommon/TokenizerLoader.swift)와 [Tokenizer](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/Libraries/MLXLMCommon/Tokenizer.swift) 공개 인터페이스를 따릅니다. [공식 어댑터 구현](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/Libraries/MLXHuggingFaceMacros/HuggingFaceIntegrationMacros.swift)을 참고해 Swift Transformers의 로컬 토크나이저를 연결합니다. MLX Swift LM의 MIT 고지는 아래에 보존합니다.

[build-metal.sh](build-metal.sh)는 MLX Swift 패키지의 [Metal 소스](https://github.com/ml-explore/mlx-swift/tree/4838dd67987ffb10bfa75005cdf5f8766171d3e8/Source/Cmlx/mlx-generated/metal)를 로컬에서 컴파일합니다. MLX Swift가 참조하는 구성 요소는 [MLX](https://github.com/ml-explore/mlx/blob/cfc675e9e59cb6ee29a647cf8fe87ef844eff879/LICENSE), [MLX C](https://github.com/ml-explore/mlx-c/blob/663004b70284a9b0dae055bd7e6391224446d7d9/LICENSE), [metal-cpp](https://github.com/ml-explore/mlx-swift/blob/4838dd67987ffb10bfa75005cdf5f8766171d3e8/Source/Cmlx/metal-cpp/LICENSE.txt), [{fmt}](https://github.com/ml-explore/mlx-swift/blob/4838dd67987ffb10bfa75005cdf5f8766171d3e8/Source/Cmlx/fmt/LICENSE), [JSON for Modern C++](https://github.com/ml-explore/mlx-swift/blob/4838dd67987ffb10bfa75005cdf5f8766171d3e8/Source/Cmlx/json/LICENSE.MIT)입니다.

[MLX Swift LM의 XGrammar 고지](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/Libraries/MLXCXGrammar/xgrammar/NOTICE)와 [라이선스](https://github.com/ml-explore/mlx-swift-lm/blob/ca661dc6885f8603e911746838b60d312439a368/Libraries/MLXCXGrammar/xgrammar/LICENSE), [Swift Crypto의 BoringSSL 및 XKCP 출처](https://github.com/apple/swift-crypto/blob/df01f95c89b1e93435419ed15ffd51c9d98293db/README.md#acknowledgements)도 각 패키지에 기록되어 있습니다.

## 모델과 시스템 구성 요소

- [mlx-community/Qwen3.5-9B-4bit](https://huggingface.co/mlx-community/Qwen3.5-9B-4bit)는 [Qwen3.5-9B](https://huggingface.co/Qwen/Qwen3.5-9B)를 MLX용으로 변환한 모델입니다. 배포처는 [Apache License 2.0](https://huggingface.co/Qwen/Qwen3.5-9B/blob/main/LICENSE)을 명시합니다. 사용자가 직접 선택한 다른 모델은 해당 배포처의 조건을 확인하세요.
- Apple 시스템 모델은 macOS의 [Foundation Models](https://developer.apple.com/documentation/foundationmodels) 프레임워크를 통해 사용합니다. Apple 시스템 모델과 macOS 프레임워크는 Apple이 별도로 제공합니다.
- 대화 저장 기능은 macOS의 시스템 SQLite 라이브러리를 사용합니다. [SQLite 저작권 안내](https://sqlite.org/copyright.html)에 따르면 SQLite의 저자는 코드를 퍼블릭 도메인에 기증했습니다.

## MIT 고지

아래 구성 요소는 같은 MIT 허가 및 보증 면책 문구를 사용합니다.

```text
MLX Swift       Copyright (c) 2023 ml-explore
MLX Swift LM    Copyright (c) 2024 ml-explore
MLX             Copyright © 2023 Apple Inc.
MLX C           Copyright (c) 2023 ml-explore
yyjson          Copyright (c) 2020 YaoYuan <ibireme@gmail.com>
nlohmann/json   Copyright (c) 2013-2022 Niels Lohmann

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### EventSource

```text
Copyright 2025 Mattt (https://mat.tt)

Permission is hereby granted, free of charge, to any person obtaining a
copy of this software and associated documentation files (the "Software"),
to deal in the Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, sublicense,
and/or sell copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
```

### {fmt}

```text
Copyright (c) 2012 - present, Victor Zverovich and {fmt} contributors

Permission is hereby granted, free of charge, to any person obtaining
a copy of this software and associated documentation files (the
"Software"), to deal in the Software without restriction, including
without limitation the rights to use, copy, modify, merge, publish,
distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to
the following conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

--- Optional exception to the license ---

As an exception, if, as a result of your compiling your source code, portions
of this Software are embedded into a machine-executable object form of such
source code, you may redistribute such embedded portions in such object form
without including the above copyright and permission notices.
```

## Apache License 2.0 및 원 저작자 고지

[Apache License 2.0 전문](https://www.apache.org/licenses/LICENSE-2.0)은 Apache-2.0으로 표시된 구성 요소의 기본 라이선스입니다. Swift Collections, Swift Numerics, Swift Syntax의 런타임 예외 조항은 위 표에서 각 패키지의 라이선스 문서 마지막 부분에 있습니다.

### SwiftASN1

```text

                            The SwiftASN1 Project
                            =====================

Please visit the SwiftASN1 web site for more information:

  * https://github.com/apple/swift-asn1

Copyright 2022 The SwiftASN1 Project

The SwiftASN1 Project licenses this file to you under the Apache License,
version 2.0 (the "License"); you may not use this file except in compliance
with the License. You may obtain a copy of the License at:

  https://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
License for the specific language governing permissions and limitations
under the License.

Also, please refer to each LICENSE.txt file, which is located in
the 'license' directory of the distribution file, for the license terms of the
components that this product depends on.

---

This product contains derivations of various scripts from SwiftNIO.

  * LICENSE (Apache License 2.0):
    * https://www.apache.org/licenses/LICENSE-2.0
  * HOMEPAGE:
    * https://github.com/apple/swift-nio

---

This product contains derivations of various scripts from Swift OpenAPI Generator.

  * LICENSE (Apache License 2.0):
    * https://www.apache.org/licenses/LICENSE-2.0
  * HOMEPAGE:
    * https://github.com/apple/swift-openapi-generator
```

### Swift Crypto

```text
                            The SwiftCrypto Project
                            =======================

Please visit the SwiftCrypto web site for more information:

  * https://github.com/apple/swift-crypto

Copyright 2019 The SwiftCrypto Project

The SwiftCrypto Project licenses this file to you under the Apache License,
version 2.0 (the "License"); you may not use this file except in compliance
with the License. You may obtain a copy of the License at:

  https://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
License for the specific language governing permissions and limitations
under the License.

Also, please refer to each LICENSE.<component>.txt file, which is located in
the 'license' directory of the distribution file, for the license terms of the
components that this product depends on.

-------------------------------------------------------------------------------

This product contains test vectors from Google's wycheproof project.

  * LICENSE (Apache License 2.0):
    * https://github.com/C2SP/wycheproof/blob/31387e2cd596587c859c611027b6a44d2e2b65ff/LICENSE
  * HOMEPAGE:
    * https://github.com/google/wycheproof

---

This product contains a derivation of various files from SwiftNIO.

  * LICENSE (Apache License 2.0):
    * https://www.apache.org/licenses/LICENSE-2.0
  * HOMEPAGE:
    * https://github.com/apple/swift-nio
```

## 결 0.5의 선택 모델과 평가 자료

- [Qwen3.5-4B](https://huggingface.co/Qwen/Qwen3.5-4B/blob/main/LICENSE) · Apache 2.0 · [사용한 MLX 변환본](https://huggingface.co/mlx-community/Qwen3.5-4B-4bit/tree/0e7ffd5c629ef7719d4cbc04069232580bfa9d9c)
- [Nanbeige4.3-3B](https://huggingface.co/Nanbeige/Nanbeige4.3-3B) · [사용한 MLX 변환본](https://huggingface.co/mlx-community/Nanbeige4.3-3B-OptiQ-4bit/tree/c87780909fd6a2b9074c35a7bbc2ff6dd74c8d13)
- [KMMLU](https://huggingface.co/datasets/HAERAE-HUB/KMMLU)와 [MultiPL-E](https://huggingface.co/datasets/nuprl/MultiPL-E)는 별도 다운로드합니다. 공개 문제 본문과 정답 코드, 모델 가중치는 이 소스 저장소에 포함하지 않습니다. 어댑터 학습과 선택을 위한 한국어 예시와 가상 창 데이터는 이 프로젝트에서 작성했습니다.
