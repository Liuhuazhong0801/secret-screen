.PHONY: app dmg update-feed run test clean

app:
	./scripts/build-app.sh

dmg:
	./scripts/build-dmg.sh

update-feed: dmg
	./scripts/build-update-feed.sh

run: app
	./scripts/launch-app.sh

test:
	./scripts/swiftpm.sh run SecretScreenChecks

clean:
	rm -rf .build dist
