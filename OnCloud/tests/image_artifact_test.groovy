import org.codehaus.groovy.control.CompilerConfiguration

abstract class ImageArtifactPipeline extends Script {
    boolean stageEnabled = true
    def pipeline(Closure body) { body() }
    def agent(value) {}
    def environment(Closure body) {}
    def parameters(Closure body) {}
    def options(Closure body) {}
    def post(Closure body) {}
    def stages(Closure body) { body() }
    def stage(String name, Closure body) {
        if (binding.hasVariable('allowedStages') && !(name in binding.allowedStages)) return
        stageEnabled = true
        body()
    }
    def when(Closure body) { body() }
    def expression(Closure body) { stageEnabled = body() as boolean }
    def steps(Closure body) { if (stageEnabled) body() }
    def script(Closure body) { body() }
    def dir(path, Closure body) { body() }
    def checkout(value) {}
    def echo(value) {}
    def error(value) { throw new RuntimeException(value.toString()) }
    def sh(value) { binding.commands << value.toString() }
    def archiveArtifacts(Map value) { binding.archives << value }
    def specific(value) { value }
    def deleteDir() {}
    def copyArtifacts(Map value) {
        binding.copies << value
        if (binding.missingArtifact) throw new RuntimeException('missing artifact')
    }
    def withEnv(value, Closure body) { body() }
    def usernamePassword(value) { value }
    def withCredentials(value, Closure body) { body() }
}

def configuration = new CompilerConfiguration(scriptBaseClass: ImageArtifactPipeline.name)
def runBuild = { String file, Map overrides = [:], boolean missing = false ->
    def cloud = file.contains('/AWS/') ? 'aws' : 'azure'
    def commands = []
    def archives = []
    def copies = []
    def params = [
        PRIMARY_TAG: 'candidate-test', PROMOTE_SOURCE_TAG: '', PROMOTE_SOURCE_BUILD: '',
        ARCHIVE_TEST_IMAGE: true, MULTI_PLATFORM_BUILD: false, PUSH_SECONDARY_TAG: false,
        REFRESH_JENKINSFILE: false, BUILD_BRANCH: 'main', TF_QS_VER: 'main', SECONDARY_TAG: ''
    ] + overrides
    def binding = new Binding([
        any: 'any', params: params, currentBuild: [result: null], commands: commands,
        archives: archives, copies: copies, missingArtifact: missing,
        env: [BUILD_NUMBER: '10', JOB_NAME: "build-${cloud}", DOCKER_REGISTRY: 'docker.io',
              IMAGE_NAME: "example/${cloud}", DOCKERFILE_DIR: 'build', DOCKER_CREDENTIALS_ID: 'test'],
        DOCKER_REGISTRY: 'docker.io', IMAGE_NAME: "example/${cloud}", DOCKERFILE_DIR: 'build'
    ])
    def error = null
    try {
        new GroovyShell(this.class.classLoader, binding, configuration).evaluate(new File(file))
    } catch (RuntimeException e) {
        error = e
    }
    [commands: commands, archives: archives, copies: copies, error: error]
}

['OnCloud/AWS/build/Jenkinsfile.Build', 'OnCloud/Azure/build/Jenkinsfile.Build'].each { file ->
    def candidate = runBuild(file)
    assert !candidate.error
    assert candidate.archives*.artifacts == ['candidate-image.tar']
    assert candidate.commands.any { it.contains('docker save') }
    assert !candidate.commands.any { it.contains('docker push') || it.contains('--push') }

    def promoteParams = [PRIMARY_TAG: 'latest', PROMOTE_SOURCE_TAG: 'candidate-test',
                         PROMOTE_SOURCE_BUILD: '10', ARCHIVE_TEST_IMAGE: false]
    def promotion = runBuild(file, promoteParams)
    assert !promotion.error
    assert promotion.copies[0].selector == '10'
    assert promotion.commands.any { it.contains('docker load') && it.contains('docker push "$TARGET_IMAGE"') }
    assert !promotion.commands.any { it.contains('docker build ') }

    def missing = runBuild(file, promoteParams, true)
    assert missing.error?.message == 'missing artifact'
    assert !missing.commands.any { it.contains('docker push') }

    def invalid = runBuild(file, promoteParams + [PROMOTE_SOURCE_BUILD: 'bad'])
    assert invalid.error
    assert !invalid.commands.any { it.contains('docker push') }
}
def runDeploy = { String file, Map overrides = [:], boolean missing = false ->
    def commands = []
    def copies = []
    def params = [
        BUILD_LOCAL_IMAGE: false, IMAGE_ARTIFACT_JOB: 'build-aws',
        IMAGE_ARTIFACT_BUILD: '10', IMAGE_TAG: 'candidate-test'
    ] + overrides
    def binding = new Binding([
        any: 'any', params: params, commands: commands, copies: copies, missingArtifact: missing,
        allowedStages: ['Load Archived Test Image', 'Pull Docker Image'],
        env: [BUILD_NUMBER: '42', DOCKER_IMAGE: 'example/image:candidate-test']
    ])
    def error = null
    try {
        new GroovyShell(this.class.classLoader, binding, configuration).evaluate(new File(file))
    } catch (RuntimeException e) {
        error = e
    }
    [commands: commands, copies: copies, error: error]
}

['AWS', 'Azure'].each { cloud ->
    ['DeployHoL', 'TestDeployHoL'].each { job ->
        def file = "OnCloud/${cloud}/build/Jenkinsfile.${job}"
        def archived = runDeploy(file)
        assert !archived.error
        assert archived.copies[0].selector == '10'
        assert archived.commands.any { it.contains('docker load') }
        assert !archived.commands.any { it.contains('docker pull') }

        def missing = runDeploy(file, [:], true)
        assert missing.error?.message == 'missing artifact'
        assert !missing.commands.any { it.contains('docker pull') }

        def invalid = runDeploy(file, [IMAGE_ARTIFACT_BUILD: ''])
        assert invalid.error
        assert !invalid.commands.any { it.contains('docker pull') }

        def registry = runDeploy(file, [IMAGE_ARTIFACT_JOB: '', IMAGE_ARTIFACT_BUILD: ''])
        assert !registry.error
        assert registry.commands.any { it.contains('docker pull') }
    }
}
println 'Archived image build and promotion scenarios passed'
