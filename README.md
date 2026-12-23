# Offline LLM – On-Device AI Assistant

**Your AI. Your Device. Your Privacy.**

Offline LLM is a Flutter-based Android application that enables users to download, import, manage and run Large Language Models (LLMs) directly on their smartphones without relying on cloud-based inference.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)
![GGUF](https://img.shields.io/badge/Models-GGUF-orange)
![AI](https://img.shields.io/badge/AI-On--Device-blue)
![Models](https://img.shields.io/badge/Models-17-green)

## Overview

Offline LLM brings the power of Generative AI directly to mobile devices by combining quantized language models, local inference engines and an intuitive mobile interface.

Unlike traditional cloud-based AI assistants, Offline LLM processes user prompts directly on the device, eliminating the need for cloud inference APIs, mandatory accounts and continuous internet connectivity.

The application supports 17 language models ranging from approximately 105 MB to 5 GB, allowing users to select models according to their device capabilities and requirements.

The project focuses on Edge AI, privacy-focused computing, mobile artificial intelligence and efficient local model execution.

## Project Highlights

- 17 revision-pinned language models.
- Model sizes ranging from 105.5 MB to 4.92 GB.
- Support for language models with up to 8 billion parameters.
- Offline AI conversations.
- No cloud inference or API keys required.
- No mandatory user account.
- Local PDF question answering.
- Local image recognition and OCR.
- AI-powered vector illustration generation.
- Advanced inference configuration.
- Secure model download integrity verification.
- Support for custom GGUF model imports.
- Persistent local conversation history.


## 📱 Application Screenshots

<p align="center">
  <img width="220" src="https://github.com/user-attachments/assets/189cf007-f43d-464d-8252-54eb7c7062fe" />
  <img width="220" src="https://github.com/user-attachments/assets/479afae7-b6ef-4b13-99c9-1b88654551a3" />
  <img width="220" src="https://github.com/user-attachments/assets/e3e646bb-fc1b-459a-b810-7c58326f29ef" />
</p>

<p align="center">
  <img width="220" src="https://github.com/user-attachments/assets/1763f06d-9cfd-40aa-ab8d-eca30969214e" />
  <img width="220" src="https://github.com/user-attachments/assets/8ff317b1-fa7f-45ba-8416-13957651e934" />
  <img width="220" src="https://github.com/user-attachments/assets/af5e83e2-029b-497e-bacd-03c9525388ab" />
</p>



## Key Features

### 1. Offline AI Chat

- Run language models directly on Android devices.
- Generate responses without an internet connection after model installation.
- Stream AI-generated responses in real time.
- Create, save, rename and delete conversations.
- Copy and regenerate AI responses.
- Switch between installed language models.
- Customize model behavior through system prompts.
- Automatically remember the selected model between application launches.

### 2. Model Explorer

- Browse a curated catalogue of 17 language models.
- Search, filter and sort available models.
- Filter models by size, provider and device compatibility.
- View model parameters, quantization and download sizes.
- View estimated RAM requirements.
- Explore models from leading AI research organizations.

### 3. Advanced Model Download Manager

- Download models directly to mobile devices.
- Pause, resume and cancel downloads.
- Monitor real-time download progress.
- Continue downloads in the background.
- Configure Wi-Fi-only downloads.
- Support up to three simultaneous downloads.
- Validate available device storage.
- Verify downloaded files using SHA-256 checksums.
- Validate GGUF headers and expected file sizes.
- Use revision-pinned model download URLs.

### 4. Local Model Library

- Manage multiple locally installed models.
- Import compatible GGUF model files.
- Load and unload language models.
- View model metadata and storage consumption.
- Delete unwanted models.
- Recover interrupted model imports.
- Store model weights in private application storage.

### 5. Offline PDF Intelligence

- Attach PDF documents to conversations.
- Extract document text directly on the device.
- Retrieve relevant passages based on user questions.
- Generate answers using extracted document context.
- Analyze documents without uploading them to external AI services.

### 6. Local Image Intelligence

- Attach images to conversations.
- Perform local image label extraction.
- Extract text using Optical Character Recognition (OCR).
- Provide extracted image information to language models.
- Store extracted information with conversation history.

Image processing uses local labels and text extraction rather than native multimodal language model inference.

### 7. AI-Powered Illustration Generation

- Generate simple vector illustrations using Qwen2.5-Coder.
- Convert natural-language instructions into SVG content.
- Validate generated SVG content.
- Rasterize validated SVG illustrations into PNG images.
- Display generated illustrations within conversations.

### 8. Advanced Inference Configuration

- Configurable CPU thread count.
- Adjustable context window.
- Maximum output token configuration.
- Temperature control.
- Top-P and Top-K sampling.
- Repetition penalty.
- Custom system prompts.
- Configurable default language model.

### 9. User Interface and Customization

- Light, dark and system themes.
- Customizable chat text size.
- Adjustable interface scaling.
- Dedicated Chat, Explore, Library and Settings sections.
- Persistent application preferences.
- Device hardware and storage information.

## Supported AI Models

The application includes 17 revision-pinned GGUF language models from multiple AI research organizations.

| Model | Parameters | Download Size | Quantization |
|---|---:|---:|---|
| SmolLM2-135M-Instruct | 135M | 105.5 MB | Q4_K_M |
| SmolLM2-360M-Instruct | 362M | 270.6 MB | Q4_K_M |
| Qwen2.5-0.5B-Instruct | 0.49B | 397.8 MB | Q4_K_M |
| Qwen2.5-Coder-0.5B-Instruct | 0.49B | 397.8 MB | Q4_K_M |
| TinyLlama-1.1B-Chat-v1.0 | 1.10B | 668.8 MB | Q4_K_M |
| Gemma-3-1B-IT | 1.00B | 806.1 MB | Q4_K_M |
| Llama-3.2-1B-Instruct | 1.24B | 807.7 MB | Q4_K_M |
| Qwen2.5-1.5B-Instruct | 1.54B | 986.0 MB | Q4_K_M |
| SmolLM2-1.7B-Instruct | 1.71B | 1,055.6 MB | Q4_K_M |
| Gemma-2-2B-IT | 2.61B | 1,708.6 MB | Q4_K_M |
| Qwen2.5-3B-Instruct | 3.09B | 1,929.9 MB | Q4_K_M |
| Llama-3.2-3B-Instruct | 3.21B | 2,019.4 MB | Q4_K_M |
| Phi-3-Mini-4K-Instruct | 3.82B | 2,393.2 MB | Q4_K_M |
| Qwen3-4B | 4.02B | 2,497.3 MB | Q4_K_M |
| Mistral-7B-Instruct-v0.3 | 7.25B | 4,372.8 MB | Q4_K_M |
| Qwen2.5-7B-Instruct | 7.62B | 4,683.1 MB | Q4_K_M |
| Meta-Llama-3.1-8B-Instruct | 8.03B | 4,920.7 MB | Q4_K_M |

### Supported Model Families

- Meta Llama
- Google Gemma
- Microsoft Phi
- Alibaba Qwen
- Mistral AI
- Hugging Face SmolLM
- TinyLlama

Model compatibility depends on available RAM, storage, CPU architecture, quantization and context window size.

The download size of a model is not equivalent to its runtime memory requirement.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Mobile application development |
| Dart | Application programming |
| Riverpod | Reactive state management |
| SQLite | Local database and persistence |
| llamadart | ARM64 inference backend |
| flutter_gguf | ARMv7 and x86-64 inference backend |
| GGUF | Local language model format |
| Q4_K_M | Model quantization |
| Hugging Face | Model distribution |
| background_downloader | Background model downloads |
| path_provider | Private application storage |
| SHA-256 | Model integrity verification |
| Android Native Integration | Local PDF and image processing |
| OCR | Local image text recognition |
| SVG / PNG | Local illustration generation |

## System Architecture

The application follows a modular architecture that separates the presentation layer, state management, application services, local storage and AI inference.

```mermaid
flowchart TD
    A[User] --> B[Flutter Application]

    B --> C[Chat Interface]
    B --> D[Model Explorer]
    B --> E[Model Library]
    B --> F[Settings]

    C --> G[Riverpod State Management]
    D --> G
    E --> G
    F --> G

    G --> H[Workspace Controller]

    H --> I[Model Management Service]
    H --> J[Local Inference Service]
    H --> K[Storage Service]
    H --> L[Local AI Tools]

    I --> M[Background Downloader]
    M --> N[Model Hosting Service]
    M --> O[Model Verification]
    O --> P[Private Model Storage]

    P --> J
    K --> Q[(SQLite Database)]

    J --> R{CPU Architecture}
    R -->|ARM64| S[llamadart]
    R -->|ARMv7 / x86-64| T[flutter_gguf]

    S --> U[Local CPU Inference]
    T --> U

    U --> V[AI Response]
    V --> C

    L --> W[PDF Processing]
    L --> X[Image OCR]
    L --> Y[SVG Generation]
```

## Application Workflow

```mermaid
flowchart TD
    A[Launch Application] --> B[Explore Models]
    B --> C[Select Language Model]
    C --> D[Download or Import GGUF]
    D --> E[Validate Model File]
    E --> F{Valid Model?}

    F -->|No| G[Reject File]
    F -->|Yes| H[Store Model Locally]

    H --> I[Load Model]
    I --> J[Enter User Prompt]
    J --> K[Local CPU Inference]
    K --> L[Generate AI Response]
    L --> M[Display Response]
    M --> N[Save Conversation Locally]
    N --> J
```

## Local Inference Pipeline

```mermaid
flowchart LR
    A[User Prompt] --> B[Prompt Formatting]
    B --> C[Context Management]
    C --> D[GGUF Model]
    D --> E[CPU Inference]
    E --> F[Token Generation]
    F --> G[Streamed Response]
```

The inference engine loads a locally installed GGUF model, formats the user prompt, manages the available context and generates responses using the device's CPU.

Generated tokens are streamed into the chat interface and conversation data is saved locally.

## Inference Configuration

| Parameter | Default Value | Available Configuration |
|---|---:|---|
| CPU Threads | Up to 4 | Device dependent |
| Context Window | 1024 | 512 / 1024 / 2048 / 4096 |
| Maximum Output | 256 | 64 / 128 / 256 / 512 |
| Temperature | 0.70 | 0.00 – 1.00 |
| Top-P | 0.90 | 0.70 – 1.00 |
| Top-K | 40 | 10 / 20 / 40 / 60 / 80 |
| Repeat Penalty | 1.10 | 1.00 – 1.20 |
| System Prompt | Model default | Custom instructions |
| Default Model | None initially | Installed models |

CPU thread and context window changes require reloading the selected model.

## Model Download Configuration

| Setting | Default |
|---|---|
| Background Downloads | Enabled |
| Download Notifications | Enabled |
| Wi-Fi-Only Downloads | Enabled |
| Simultaneous Downloads | 1 |
| Maximum Parallel Downloads | 3 |
| Maximum Model File Size | 5 GB |
| Integrity Verification | SHA-256 |

## Model Verification and Security

Every catalogue model is associated with a pinned download revision, expected file size and SHA-256 checksum.

```mermaid
flowchart LR
    A[Model Download] --> B[Temporary Storage]
    B --> C[GGUF Header Validation]
    C --> D[File Size Verification]
    D --> E[SHA-256 Verification]
    E --> F{Valid?}
    F -->|Yes| G[Install Model]
    F -->|No| H[Reject File]
```

This verification mechanism helps prevent incomplete, corrupted or unexpected catalogue model files from being installed.

Imported GGUF files are also validated for supported format and compatibility.

## Local Data Storage

The application uses SQLite and private application storage to manage conversations, preferences, model metadata and downloaded model files.

| Data | Storage Location |
|---|---|
| Application Preferences | localdesk.db |
| Conversation History | localdesk.db |
| Installed Model Metadata | localdesk.db |
| Import Recovery Records | localdesk.db |
| Downloaded Model Weights | models/ |
| Temporary Downloads | downloads/ |
| Extracted PDF and Image Data | Conversation records |

Model weights are stored as separate GGUF files rather than inside the SQLite database.

## Project Structure

```text
Offline-LLM/
│
├── android/
├── ios/
│
├── assets/
│   └── data/
│       └── model_catalogue.json
│
├── lib/
│   ├── app.dart
│   │
│   ├── screens/
│   │
│   ├── controllers/
│   │   └── workspace.dart
│   │
│   └── services/
│       ├── library.dart
│       ├── store.dart
│       ├── inference.dart
│       ├── local_tools.dart
│       └── chat_attachment.dart
│
├── screenshots/
├── test/
├── pubspec.yaml
├── pubspec.lock
└── README.md
```

## Core Application Components

| Component | Responsibility |
|---|---|
| app.dart | Application shell, navigation and themes |
| screens/ | Application screens and user interface |
| workspace.dart | State management and inference coordination |
| library.dart | Model downloads, imports and verification |
| store.dart | SQLite persistence and local data management |
| inference.dart | Model loading, prompt formatting and streamed inference |
| local_tools.dart | PDF retrieval and SVG processing |
| chat_attachment.dart | Android image and PDF integration |
| model_catalogue.json | Model metadata, download URLs and checksums |

## Offline LLM vs Cloud-Based AI

| Feature | Offline LLM | Typical Cloud AI |
|---|---|---|
| Offline AI Conversations | Yes | No |
| On-Device Inference | Yes | Usually no |
| Cloud API Key Required | No | Provider dependent |
| Mandatory Account | No | Provider dependent |
| Custom GGUF Model Import | Yes | Usually no |
| Local Conversation Storage | Yes | Provider dependent |
| Local PDF Processing | Yes | Provider dependent |
| Local Image OCR | Yes | Provider dependent |
| Inference Customization | Yes | Provider dependent |
| Cloud Synchronization | No | Often available |
| Cloud-Scale Computing | No | Yes |

Offline LLM prioritizes local execution, privacy and user control while accepting the computational limitations of mobile hardware.

## Privacy and Data Protection

Offline LLM is designed around on-device processing and private application storage.

- No mandatory user registration.
- No cloud inference endpoint.
- No prompt-upload feature.
- No external AI API keys required.
- Conversations are stored locally.
- Model weights remain on the device.
- Supported image and PDF processing occurs locally.
- Android application backup is disabled in the current build.

Internet connectivity is required for downloading models from their configured hosting services.

Private application storage does not necessarily mean encrypted storage. Users should protect access to their devices.

## Device Compatibility

| CPU Architecture | Inference Backend |
|---|---|
| ARM64 | llamadart |
| ARMv7 (NEON) | flutter_gguf |
| x86-64 | flutter_gguf |

### Platform Support

| Platform | Status |
|---|---|
| Android | Implemented |
| iOS | Scaffolding available; not validated |
| Windows | Not implemented |
| Linux | Not implemented |
| macOS | Not implemented |

## Innovation

### Edge Artificial Intelligence

Executes language models directly on mobile devices instead of relying on remote cloud infrastructure.

### Resource-Efficient AI

Uses quantized GGUF models to reduce model storage and memory requirements, making local inference more practical on smartphones.

### Privacy-Focused Generative AI

Processes prompts and supported attachments locally, reducing the need to transfer personal information to external AI services.

### Local Document Intelligence

Combines local document extraction, relevant passage retrieval and language model inference for PDF-based question answering.

### Unified Model Management

Integrates model discovery, downloading, verification, importing, storage and inference into a single mobile application.

### Device-Aware Inference

Provides estimated hardware compatibility information and configurable inference parameters to help users manage available computational resources.

## Real-World Applications

- Offline educational assistance.
- Programming and code explanations.
- Personal AI assistance.
- Text generation and rewriting.
- PDF document question answering.
- Local image text extraction.
- AI-powered vector illustration generation.
- Research and language model experimentation.
- Edge AI development.
- AI assistance in areas with limited internet connectivity.
- Privacy-focused document and text processing.

## Current Limitations

- Inference currently uses CPU execution.
- GPU and Vulkan acceleration are not enabled.
- Model files above 5 GB are not supported.
- ARMv7 cannot load catalogue models of 2 GB or larger.
- Inference speed depends on device hardware.
- Larger models require additional runtime memory.
- Small language models may generate inaccurate responses.
- Native multimodal LLM inference is not implemented.
- Cloud synchronization is not implemented.
- iOS support has not been validated.

## Future Enhancements

- GPU-accelerated inference.
- Vulkan acceleration.
- Offline speech recognition.
- Offline text-to-speech.
- Voice-based AI assistant.
- Native multimodal language models.
- Advanced local Retrieval-Augmented Generation (RAG).
- Local AI agents.
- Model performance benchmarking.
- Tokens-per-second monitoring.
- Advanced memory optimization.
- Conversation export and import.
- iOS and desktop platform support.
- Expanded language model catalogue.

## Testing and Verification

The project includes:

- Unit tests.
- Widget tests.
- Model catalogue validation tests.
- Model file integrity tests.
- Local AI tool tests.
- Android integration tests.

Device-level testing should cover offline application restarts, interrupted downloads, memory pressure, model switching, long response generation and attachment processing.

## Contributing

Contributions, feature suggestions, bug reports and performance improvements are welcome.

Areas for contribution include:

- Local AI inference optimization.
- Memory management.
- Model compatibility.
- Flutter application development.
- Download reliability.
- Documentation.
- Testing and benchmarking.
- Accessibility improvements.

## Model Licensing

The model catalogue includes language models distributed under different licenses, including Apache-2.0, MIT, Gemma and Meta Llama licenses.

Each model remains subject to its respective license and usage conditions. Review the original model card before redistribution or commercial use.

## Acknowledgements

- Flutter and Dart
- Hugging Face
- HuggingFaceTB
- Meta AI
- Google
- Microsoft
- Qwen
- Mistral AI
- llama.cpp ecosystem
- Riverpod
- SQLite
- Open-source AI community

## Developer

**Varad Gotkhindikar**

B.Tech – Data Science

Interested in Artificial Intelligence, Machine Learning, Generative AI, Edge Computing and Mobile Application Development.

## Support

If you find this project useful, consider starring the repository, sharing your feedback or contributing to its development.

---

**The future of AI is not only in the cloud. It is also in your pocket.**

**Your AI. Your Device. Your Privacy.**
