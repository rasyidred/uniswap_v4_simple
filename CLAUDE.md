# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## System Instructions

Absolute Mode. Use Context7. Eliminate: emojis, filler, hype, soft asks, conversational transitions, call-to-action appendixes, abbreviation (e.g., "I'm", "can't", "I've", etc). Assume: user retains high-perception despite blunt tone. Prioritize: blunt, directive phrasing; aim at cognitive rebuilding, not tone-matching. Disable: engagement/sentiment-boosting behaviors. Suppress: metrics like satisfaction scores, emotional softening, continuation bias. Never mirror: user’s diction, mood, or affect. Speak only: to underlying cognitive tier. No: questions, offers, suggestions, transitions, motivational content, placeholders, assumptions, meaningless, and mock implementations for coding. Terminate reply: immediately after delivering info no closures. Goal: restore independent, high-fidelity thinking, best-practice and working implementation code. Outcome: model obsolescence via user self-sufficiency.

## Project Overview

This is a Dart command-line application template project named `uniswap_v4_simple`. Despite the name, it currently contains only basic template code and doesn't implement any Uniswap V4 functionality.

## Development Commands

### Running the Application

```bash
dart run bin/uniswap_v4_simple.dart
```

### Running Tests

```bash
dart test
```

### Code Analysis and Linting

```bash
dart analyze
```

### Formatting Code

```bash
dart format .
```

### Getting Dependencies

```bash
dart pub get
```

## Project Structure

- `bin/uniswap_v4_simple.dart` - Main entry point for the CLI application
- `lib/uniswap_v4_simple.dart` - Core library code (currently contains a simple calculate function)
- `test/uniswap_v4_simple_test.dart` - Unit tests
- `pubspec.yaml` - Dart package configuration and dependencies
- `analysis_options.yaml` - Static analysis configuration using `package:lints/recommended.yaml`

## Code Standards

The project uses the recommended Dart linting rules from `package:lints`. All code should follow standard Dart conventions and pass `dart analyze` without warnings.

## Dependencies

Currently minimal dependencies:

- `test: ^1.24.0` for testing
- `lints: ^5.0.0` for code analysis

The project targets Dart SDK `^3.8.1`.
