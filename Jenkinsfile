pipeline {
    agent any

    triggers { githubPush() }            // start on every GitHub push (webhook)

    options {
        disableConcurrentBuilds()        // two builds must never deploy at once
        timestamps()
        timeout(time: 15, unit: 'MINUTES')
    }

    environment {
        IMAGE          = 'csc418-portal'
        DOCKER_TEST    = "portal-test-docker-${env.BUILD_NUMBER}"
        COMPOSE_TEST   = "portal-test-compose-${env.BUILD_NUMBER}"
        // Bonus: set to '<dockerhub-user>/csc418-portal' to enable the push.
        DOCKERHUB_REPO = ''
    }

    stages {
        stage('Docker versions') {
            steps {
                sh 'docker version'
                sh 'docker compose version'
            }
        }

        stage('Build') {
            steps {
                sh 'rm -rf reports && mkdir -p reports'
                // Tag = commit SHA. compose.yaml reads IMAGE_TAG, so later stages use this image.
                script { env.IMAGE_TAG = sh(script: 'git rev-parse HEAD', returnStdout: true).trim() }
                sh 'docker build -t "$IMAGE:$IMAGE_TAG" -t "$IMAGE:build-$BUILD_NUMBER" .'
            }
        }

        stage('Test with Docker') {
            steps {
                sh '''
                    set +e
                    docker run --name "$DOCKER_TEST" -e DATA_DIR=/tmp/test-data "$IMAGE:$IMAGE_TAG" \
                        python -m pytest -v --junitxml=/tmp/junit.xml -o junit_suite_name=docker-run
                    status=$?
                    docker cp "$DOCKER_TEST:/tmp/junit.xml" reports/junit-docker.xml
                    docker rm -f "$DOCKER_TEST"
                    exit $status
                '''
            }
        }

        stage('Test with Compose') {
            steps {
                sh '''
                    set +e
                    docker compose run --name "$COMPOSE_TEST" test \
                        python -m pytest -v --junitxml=/tmp/junit.xml -o junit_suite_name=docker-compose
                    status=$?
                    docker cp "$COMPOSE_TEST:/tmp/junit.xml" reports/junit-compose.xml
                    docker rm -f "$COMPOSE_TEST"
                    exit $status
                '''
            }
        }

        // Reached only if both test stages passed.
        stage('Deploy') {
            steps {
                sh 'docker compose up -d --no-build portal'
            }
        }

        // Bonus: the build fails unless the deployed portal is healthy and answers HTTP.
        stage('Health check') {
            steps {
                sh '''
                    cid=$(docker compose ps -q portal)
                    for i in $(seq 1 30); do
                        state=$(docker inspect -f '{{.State.Health.Status}}' "$cid")
                        echo "Attempt $i: $state"
                        [ "$state" = healthy ] && break
                        sleep 2
                    done
                    if [ "$state" != healthy ]; then
                        docker compose logs --tail 50 portal
                        exit 1
                    fi
                    # Real HTTP request over the Compose network (works wherever Jenkins runs).
                    docker run --rm --network csc418-portal_default "$IMAGE:$IMAGE_TAG" python -c \
                        "import urllib.request as u; r = u.urlopen('http://portal:5000/health', timeout=5); print('HTTP', r.status, r.read().decode())"
                '''
            }
        }
    }

    post {
        always {
            junit testResults: 'reports/*.xml', allowEmptyResults: true
            // Safety net: temporary test containers are removed even if a build is aborted.
            sh 'docker rm -f "$DOCKER_TEST" "$COMPOSE_TEST" >/dev/null 2>&1 || true'
        }
        // Bonus: push only after the WHOLE build has passed.
        success {
            script {
                if (env.DOCKERHUB_REPO?.trim()) {
                    withCredentials([usernamePassword(credentialsId: 'dockerhub-creds',
                                                      usernameVariable: 'DH_USER',
                                                      passwordVariable: 'DH_TOKEN')]) {
                        // Single quotes: the secret is expanded by the shell, never by Groovy.
                        sh '''
                            export DOCKER_CONFIG="$(mktemp -d)"
                            trap 'docker logout >/dev/null 2>&1; rm -rf "$DOCKER_CONFIG"' EXIT
                            echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
                            docker tag "$IMAGE:$IMAGE_TAG" "$DOCKERHUB_REPO:$IMAGE_TAG"
                            docker push "$DOCKERHUB_REPO:$IMAGE_TAG"
                            echo "Image URL: https://hub.docker.com/r/$DOCKERHUB_REPO/tags"
                        '''
                    }
                } else {
                    echo 'DOCKERHUB_REPO is empty: registry push skipped.'
                }
            }
        }
    }
}
