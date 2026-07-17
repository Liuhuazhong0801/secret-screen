.PHONY: app dmg run test clean

app:
	./scripts/build-app.sh

dmg:
	./scripts/build-dmg.sh

run: app
	./scripts/launch-app.sh

test:
	./scripts/swiftpm.sh run SecretScreenChecks

clean:
	rm -rf .build dist
