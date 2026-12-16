.PHONY: s3 push pull iam cost cpu

push pull s3: | $(BIN)
	./libexec/s3.sh '$@'

iam cost cpu: | $(BIN)
	./scripts/aws.sh '$@'
