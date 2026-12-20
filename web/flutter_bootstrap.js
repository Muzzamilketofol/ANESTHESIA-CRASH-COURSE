{{flutter_js}}
{{flutter_build_config}}

// The release packager creates this worker after Flutter has emitted its files.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('study-worker.js', {updateViaCache: 'none'})
    .catch(error => console.warn('Offline launch unavailable', error));
}
_flutter.loader.load({config: {canvasKitVariant: 'full'}});
