# frozen_string_literal: true

describe '#93 non-array entity references with sibling properties' do
  subject(:definition) do
    get '/swagger_doc'
    JSON.parse(last_response.body)['definitions']['RefSiblingsParent']
  end

  let(:properties) { definition['properties'] }

  let(:app) do
    Class.new(Grape::API) do
      namespace :ref_siblings do
        class RefSiblingsChild < Grape::Entity
          expose :id, documentation: { type: 'integer' }
        end

        class RefSiblingsParent < Grape::Entity
          expose :plain, using: RefSiblingsChild
          expose :nullable, using: RefSiblingsChild, documentation: { x: { nullable: true } }
          expose :with_example, using: RefSiblingsChild, documentation: { example: { id: 1 } }
          expose :described_nullable,
                 using: RefSiblingsChild,
                 documentation: { desc: 'Described', x: { nullable: true } }
          expose :nullable_list,
                 using: RefSiblingsChild,
                 documentation: { is_array: true, x: { nullable: true } }
          expose :with_default, using: RefSiblingsChild, documentation: { default: { id: 0 } }
          expose :discriminator_ref, using: RefSiblingsChild, documentation: { is_discriminator: true }
        end

        class RefSiblingsDescribedDiscriminator < Grape::Entity
          expose :kind,
                 using: RefSiblingsChild,
                 documentation: { is_discriminator: true, desc: 'Kind' }
        end

        desc 'Get a parent', success: RefSiblingsParent
        get '/parent' do
          present({}, with: RefSiblingsParent)
        end

        desc 'Get a described discriminator', success: RefSiblingsDescribedDiscriminator
        get '/described_discriminator' do
          present({}, with: RefSiblingsDescribedDiscriminator)
        end
      end

      add_swagger_documentation format: :json
    end
  end

  it 'keeps a bare $ref when there are no siblings' do
    expect(properties['plain']).to eq('$ref' => '#/definitions/RefSiblingsChild')
  end

  it 'wraps the $ref in allOf to keep an extension' do
    expect(properties['nullable']).to eq(
      'allOf' => [{ '$ref' => '#/definitions/RefSiblingsChild' }],
      'x-nullable' => true
    )
  end

  it 'wraps the $ref in allOf to keep an example' do
    expect(properties['with_example']).to eq(
      'allOf' => [{ '$ref' => '#/definitions/RefSiblingsChild' }],
      'example' => { 'id' => 1 }
    )
  end

  it 'wraps the $ref in allOf to keep a default' do
    expect(properties['with_default']).to eq(
      'allOf' => [{ '$ref' => '#/definitions/RefSiblingsChild' }],
      'default' => { 'id' => 0 }
    )
  end

  it 'wraps the $ref once when there are several siblings' do
    expect(properties['described_nullable']).to eq(
      'allOf' => [{ '$ref' => '#/definitions/RefSiblingsChild' }],
      'description' => 'Described',
      'x-nullable' => true
    )
    expect(properties['described_nullable'].keys.last).to eq('allOf')
  end

  it 'leaves array references unwrapped since items already allow siblings' do
    expect(properties['nullable_list']).to eq(
      'type' => 'array',
      'items' => { '$ref' => '#/definitions/RefSiblingsChild' },
      'x-nullable' => true
    )
  end

  it 'keeps a bare $ref for a discriminator, whose internal marker is not a sibling' do
    expect(properties['discriminator_ref']).to eq('$ref' => '#/definitions/RefSiblingsChild')
    expect(definition['discriminator']).to eq('discriminator_ref')
  end

  context 'with a discriminator that also has a description' do
    subject(:definition) do
      get '/swagger_doc'
      JSON.parse(last_response.body)['definitions']['RefSiblingsDescribedDiscriminator']
    end

    # Fixture is not a valid Swagger discriminator (it should be a string); it only exercises the wrapping.
    # grape-swagger removes the internal :documentation marker; it must not leak next to the allOf.
    it 'wraps the $ref, leaves no internal marker behind and still detects the discriminator' do
      expect(definition['discriminator']).to eq('kind')
      expect(properties['kind']).to eq(
        'allOf' => [{ '$ref' => '#/definitions/RefSiblingsChild' }],
        'description' => 'Kind'
      )
    end
  end
end
