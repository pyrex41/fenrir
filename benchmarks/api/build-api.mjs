import {buildApplication} from '../../tools/aarch64/application-image.mjs';

const [input, output, target = 'macos-arm64'] = process.argv.slice(2);
await buildApplication(
  input,
  output,
  target,
  new Map([
    ['api-init', 'fen_api_init'],
    ['api-handle', 'fen_api_handle'],
  ]),
);
