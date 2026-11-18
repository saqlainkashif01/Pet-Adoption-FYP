"""Export the supplied Keras breed model without retraining it.

Run using the project's isolated model-conversion Python environment.
This script does not infer the semantic class order; supply that separately.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path

os.environ.setdefault('TF_CPP_MIN_LOG_LEVEL', '2')
os.environ.setdefault('TF_ENABLE_ONEDNN_OPTS', '0')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--expected-size', type=int, default=300)
    parser.add_argument('--expected-backbone', default='efficientnetb3')
    parser.add_argument('--reported-test-accuracy', type=float)
    args = parser.parse_args()
    import tensorflow as tf
    import keras
    import numpy as np
    import tf2onnx
    import onnx

    source, output = Path(args.source), Path(args.output)
    model = keras.models.load_model(source, compile=False, safe_mode=True)
    size = args.expected_size
    if model.input_shape != (None, size, size, 3) or model.output_shape != (None, 37):
        raise ValueError(f'Unexpected model shapes: {model.input_shape}, {model.output_shape}')
    backbone_names = [layer.name.lower() for layer in model.layers]
    if not any(args.expected_backbone.lower() in name for name in backbone_names):
        raise ValueError(f'Expected {args.expected_backbone}, found {backbone_names}')

    signature = [tf.TensorSpec([1, size, size, 3], tf.float32, name='images')]

    @tf.function(input_signature=signature)
    def serve(images):
        # Disable augmentation/dropout; normalization is already inside this model.
        return {'probabilities': model(images, training=False)}

    output.parent.mkdir(parents=True, exist_ok=True)
    concrete = serve.get_concrete_function()
    captured_constants = {
        internal.name: external.numpy()
        for external, internal in concrete.graph.captures
        if external.dtype != tf.resource
    }
    converted, _ = tf2onnx.convert.from_function(
        serve, input_signature=signature, opset=17, output_path=str(output))
    # Keras Normalization stores mean/variance as captured non-resource tensors.
    # Some converter versions expose them as extra runtime inputs. Freeze the
    # exact captured tensors instead of inventing values or asking callers to
    # supply preprocessing constants.
    frozen_constants = []
    for graph_input in list(converted.graph.input):
        if graph_input.name == 'images':
            continue
        if graph_input.name not in captured_constants:
            raise ValueError(f'Unexpected extra ONNX input: {graph_input.name}')
        value = np.asarray(captured_constants[graph_input.name])
        converted.graph.initializer.append(onnx.numpy_helper.from_array(value, name=graph_input.name))
        converted.graph.input.remove(graph_input)
        frozen_constants.append({'name': graph_input.name, 'shape': list(value.shape)})
    onnx.checker.check_model(converted)
    onnx.save(converted, str(output))
    # Save deterministic parity inputs and Keras reference outputs. Compare these
    # with the actual Node ONNX runtime rather than trusting export alone.
    rng = np.random.default_rng(42)
    samples = rng.uniform(0, 255, size=(3, size, size, 3)).astype(np.float32)
    references = model(samples, training=False).numpy()
    np.savez(output.with_suffix('.parity.npz'), inputs=samples, outputs=references)
    output.with_suffix('.parity-inputs.bin').write_bytes(samples.tobytes())
    output.with_suffix('.parity-outputs.json').write_text(json.dumps(references.tolist()))
    report = {
        'source_file': source.name,
        'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
        'export_file': output.name,
        'export_sha256': hashlib.sha256(output.read_bytes()).hexdigest(),
        'input_shape': [1, size, size, 3], 'input_dtype': 'float32',
        'input_range': [0, 255], 'normalization': 'embedded in the supplied model; no external normalization',
        'backbone': args.expected_backbone,
        'output_shape': [1, 37], 'output_type': 'probabilities',
        'tensorflow_version': tf.__version__, 'keras_version': keras.__version__,
        'tf2onnx_version': tf2onnx.__version__,
        'frozen_captured_constants': frozen_constants,
        'reported_test_accuracy': args.reported_test_accuracy,
        'reported_accuracy_source': 'user; not independently reproduced by export',
    }
    output.with_suffix('.export.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
